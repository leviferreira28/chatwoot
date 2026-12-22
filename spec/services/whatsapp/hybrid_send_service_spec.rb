require 'rails_helper'

describe Whatsapp::HybridSendService do
  include_context 'with WhatsApp QR encryption'

  let(:transport) { create(:whatsapp_qr_connection) }
  let(:official) do
    create(:channel_whatsapp, provider: 'whatsapp_cloud', sync_templates: false, validate_provider_config: false, account: transport.account)
  end
  let(:contact) { create(:contact, account: official.account, phone_number: '+5575999990000') }
  let(:contact_inbox) { create(:contact_inbox, inbox: official.inbox, contact: contact, source_id: '5575999990000') }
  let(:conversation) do
    create(:conversation, account: official.account, inbox: official.inbox, contact: contact, contact_inbox: contact_inbox)
  end
  let(:message) do
    create(:message, conversation: conversation, account: official.account, inbox: official.inbox,
                     message_type: :outgoing, content: 'Seu boleto está em dia')
  end
  let(:evolution_send) { stub_request(:post, 'http://evo.test/send/text') }
  let(:official_send) do
    stub_request(:post, %r{graph\.facebook\.com/.+/messages})
      .to_return(status: 200, body: { messages: [{ id: 'wamid.official' }] }.to_json, headers: { 'content-type' => 'application/json' })
  end

  around do |example|
    with_modified_env(EVOLUTION_GO_URL: 'http://evo.test', EVOLUTION_GO_API_KEY: 'server-key') { example.run }
  end

  before { official.assign_hybrid_transport!(transport.inbox) }

  after do
    %w[MESSAGE_SOURCE_KEY::* HYBRID_TRANSPORT_*].each do |pattern|
      Redis::Alfred.scan_each(match: pattern) { |key| Redis::Alfred.delete(key) }
    end
  end

  def open_window
    create(:message, conversation: conversation, account: official.account, inbox: official.inbox, message_type: :incoming)
  end

  def echo_params(id, body)
    {
      phone_number: official.phone_number, object: 'whatsapp_business_account',
      entry: [{ changes: [{ field: 'smb_message_echoes', value: { message_echoes: [{
        from: official.phone_number.delete('+'), to: '5575999990000', id: id,
        timestamp: Time.current.to_i.to_s, text: { body: body }, type: 'text'
      }] } }] }]
    }.with_indifferent_access
  end

  it 'counts a send as confirmed when the engine answers after WhatsApp acknowledged it, with no resend' do
    evolution_send.with(body: { number: '5575999990000', text: 'Seu boleto está em dia' }.to_json, headers: { 'apikey' => transport.instance_token })
                  .to_return(status: 200, body: { message: 'success', data: { Info: { ID: '3EB0AA' } } }.to_json,
                             headers: { 'Content-Type' => 'application/json' })

    expect { described_class.new(message: message).perform }.not_to have_enqueued_job(Whatsapp::HybridConfirmationJob)

    expect(message.reload.content_attributes).to include('hybrid_state' => 'confirmed', 'hybrid_transport_id' => '3EB0AA')
    echo = "wamid.#{Base64.strict_encode64("\x18\x0D5575999990000\x15\x02\x00\x11\x18\x063EB0AA\x00")}"
    expect do
      Whatsapp::IncomingMessageWhatsappCloudService.new(inbox: official.inbox, params: echo_params(echo, 'Seu boleto está em dia'),
                                                        outgoing_echo: true).perform
    end.not_to change(Message, :count)
    expect(message.reload.source_id).to eq(echo)
  end

  context 'with Evolution API, which answers the send before WhatsApp acknowledges it' do
    let(:transport) { create(:whatsapp_qr_connection, provider: 'evolution_api') }
    let(:api_send) { stub_request(:post, "http://evo-api.test/message/sendText/#{transport.instance_name}") }

    around do |example|
      with_modified_env(EVOLUTION_API_URL: 'http://evo-api.test', EVOLUTION_API_KEY: 'api-server-key') { example.run }
    end

    it "waits for the ack, and the session's receipt confirms the message so it is never resent" do
      api_send.to_return(status: 201, body: { key: { id: 'BAE9' } }.to_json, headers: { 'Content-Type' => 'application/json' })

      expect { described_class.new(message: message).perform }.to have_enqueued_job(Whatsapp::HybridConfirmationJob).with(message)
      expect(message.reload.content_attributes).to include('hybrid_state' => 'awaiting_echo', 'hybrid_transport_id' => 'BAE9')

      receipt = { 'event' => 'messages.update', 'data' => { 'keyId' => 'BAE9', 'fromMe' => true, 'status' => 'SERVER_ACK' } }
      WhatsappQr::WebhookEventJob.perform_now(transport.id, receipt)
      Whatsapp::HybridConfirmationJob.perform_now(message)

      expect(message.reload.content_attributes['hybrid_state']).to eq('confirmed')
      expect(official_send).not_to have_been_requested
    end

    it "takes the session's own copy of the message as its confirmation" do
      api_send.to_return(status: 201, body: { key: { id: 'BAE7' } }.to_json, headers: { 'Content-Type' => 'application/json' })
      described_class.new(message: message).perform

      copy = { 'event' => 'messages.upsert',
               'data' => { 'key' => { 'id' => 'BAE7', 'remoteJid' => '5575999990000@s.whatsapp.net', 'fromMe' => true },
                           'message' => { 'conversation' => 'Seu boleto está em dia' } } }
      expect { WhatsappQr::WebhookEventJob.perform_now(transport.id, copy) }.not_to change(Message, :count)

      expect(message.reload.content_attributes['hybrid_state']).to eq('confirmed')
    end

    it 'waits longer for the ack of a text with a link, while the session builds the preview' do
      message.update!(content: 'Sua fatura: https://api.kznet.hubsoft.com.br/pdf/fatura/abc')
      api_send.to_return(status: 201, body: { key: { id: 'BAE8' } }.to_json, headers: { 'Content-Type' => 'application/json' })

      freeze_time do
        expect { described_class.new(message: message).perform }
          .to have_enqueued_job(Whatsapp::HybridConfirmationJob).with(message).at(60.seconds.from_now)
      end
    end
  end

  it 'resends through the official API once when WhatsApp does not confirm, and swallows a late echo' do
    open_window
    official_send
    message.update!(content_attributes: { 'hybrid_state' => 'awaiting_echo', 'hybrid_transport_id' => '3EB0CC' })

    Whatsapp::HybridConfirmationJob.perform_now(message)

    expect(message.reload).to have_attributes(source_id: 'wamid.official')
    expect(message.content_attributes['hybrid_state']).to eq('official_resent')

    late_echo = "wamid.#{Base64.strict_encode64("\x18\x0D5575999990000\x15\x02\x00\x11\x18\x063EB0CC\x00")}"
    expect do
      Whatsapp::IncomingMessageWhatsappCloudService.new(inbox: official.inbox, params: echo_params(late_echo, 'Seu boleto está em dia'),
                                                        outgoing_echo: true).perform
    end.not_to change(Message, :count)
    expect(message.reload.source_id).to eq('wamid.official')
  end

  it 'matches the echo of a file by the session id inside the wamid' do
    message.update!(content: 'Segue sua fatura', content_attributes: { 'hybrid_state' => 'awaiting_echo', 'hybrid_transport_id' => '3EB0DD' })
    echo_id = "wamid.#{Base64.strict_encode64("\x18\x0D5575999990000\x15\x02\x00\x11\x18\x063EB0DD\x00")}"

    expect do
      Whatsapp::IncomingMessageWhatsappCloudService.new(inbox: official.inbox, params: echo_params(echo_id, 'fatura-11-12.pdf'),
                                                        outgoing_echo: true).perform
    end.not_to change(Message, :count)
    expect(message.reload.source_id).to eq(echo_id)
  end

  it 'pauses the session after two failures and sends through the official API meanwhile' do
    open_window
    official_send
    transport.update!(status: 'connected')
    failing = evolution_send.to_return(status: 500, body: { error: 'timeout' }.to_json, headers: { 'Content-Type' => 'application/json' })

    2.times do
      failed = create(:message, conversation: conversation, account: official.account, inbox: official.inbox, message_type: :outgoing, content: 'oi')
      described_class.new(message: failed).perform
    end
    described_class.new(message: message).perform

    expect(failing).to have_been_requested.twice
    expect(message.reload.content_attributes['hybrid_state']).to eq('official_fallback')
  end

  it 'sends through the official API when the unofficial session fails inside the 24 hour window' do
    open_window
    transport.update!(status: 'connected')
    evolution_send.to_return(status: 500, body: { error: 'client not connected' }.to_json, headers: { 'Content-Type' => 'application/json' })
    official_send

    described_class.new(message: message).perform

    expect(official_send).to have_been_requested
    expect(message.reload).to have_attributes(source_id: 'wamid.official')
    expect(message.content_attributes['hybrid_state']).to eq('official_fallback')
    expect(message.content_attributes['hybrid_fallback_reason']).to include('client not connected')
  end

  it 'fails the message when the unofficial session fails outside the 24 hour window' do
    evolution_send.to_return(status: 500, body: { error: 'client not connected' }.to_json, headers: { 'Content-Type' => 'application/json' })

    described_class.new(message: message).perform

    expect(message.reload.status).to eq('failed')
    expect(message.external_error).to include('client not connected')
  end

  it 'takes the id of its echo instead of creating a copy of the message' do
    message.update!(content_attributes: { 'hybrid_state' => 'awaiting_echo' })

    expect do
      Whatsapp::IncomingMessageWhatsappCloudService.new(inbox: official.inbox, params: echo_params('wamid.hybrid-echo', 'Seu boleto está em dia'),
                                                        outgoing_echo: true).perform
    end.not_to change(Message, :count)

    expect(message.reload.source_id).to eq('wamid.hybrid-echo')
    expect(message.content_attributes['hybrid_state']).to eq('sent')
  end

  it 'matches the echo of a farewell sent while closing without opening a new conversation' do
    message.update!(content_attributes: { 'hybrid_state' => 'awaiting_echo' })
    conversation.update!(status: :resolved)

    expect do
      Whatsapp::IncomingMessageWhatsappCloudService.new(inbox: official.inbox, params: echo_params('wamid.farewell-echo', 'Seu boleto está em dia'),
                                                        outgoing_echo: true).perform
    end.not_to change(Conversation, :count)

    expect(message.reload.source_id).to eq('wamid.farewell-echo')
  end

  it 'is used for session messages of an official inbox in hybrid mode, outside the 24 hour window too' do
    allow(described_class).to receive(:new).and_call_original
    evolution_send.to_return(status: 200, body: { data: { Info: { ID: '3EB0BB' } } }.to_json, headers: { 'Content-Type' => 'application/json' })

    Whatsapp::SendOnWhatsappService.new(message: message).perform

    expect(described_class).to have_received(:new).with(message: message)
    expect(message.reload.status).not_to eq('failed')
  end

  it 'sends PIX through the official API while the window is open, since session buttons do not show on phones' do
    open_window
    official_send
    message.update!(content_attributes: { 'kz_interactive' => { 'type' => 'pix', 'code' => '00020126PIX', 'amount' => 50 } })
    allow(described_class).to receive(:new).and_call_original

    Whatsapp::SendOnWhatsappService.new(message: message).perform

    expect(described_class).not_to have_received(:new)
    expect(official_send).to have_been_requested
  end

  it 'sends PIX through the session as two texts with the window closed and swallows the echo of the first' do
    message.update!(content: "Fatura\n\n00020126PIX",
                    content_attributes: { 'kz_interactive' => { 'type' => 'pix', 'code' => '00020126PIX', 'text_body' => 'Sua fatura de R$ 50' } })
    first = evolution_send
            .with(body: hash_including(text: 'Sua fatura de R$ 50'))
            .to_return(status: 200, body: { data: { Info: { ID: '3EB0E1' } } }.to_json, headers: { 'Content-Type' => 'application/json' })
    code = stub_request(:post, 'http://evo.test/send/text')
           .with(body: hash_including(text: '00020126PIX'))
           .to_return(status: 200, body: { data: { Info: { ID: '3EB0E2' } } }.to_json, headers: { 'Content-Type' => 'application/json' })

    described_class.new(message: message).perform

    expect(first).to have_been_requested
    expect(code).to have_been_requested
    expect(message.reload.content_attributes).to include('hybrid_transport_id' => '3EB0E2', 'hybrid_extra_transport_ids' => ['3EB0E1'])

    first_echo = "wamid.#{Base64.strict_encode64("\x18\x0D5575999990000\x15\x02\x00\x11\x18\x063EB0E1\x00")}"
    expect do
      Whatsapp::IncomingMessageWhatsappCloudService.new(inbox: official.inbox, params: echo_params(first_echo, 'Sua fatura de R$ 50'),
                                                        outgoing_echo: true).perform
    end.not_to change(Message, :count)
  end

  it 'sends a contact card through the unofficial session in hybrid mode' do
    open_window
    message.update!(content_attributes: { 'kz_interactive' => { 'type' => 'contact', 'name' => 'Loja', 'phone' => '+55 75 3333-0000' } })
    allow(described_class).to receive(:new).and_call_original
    contact_send = stub_request(:post, 'http://evo.test/send/contact')
                   .to_return(status: 200, body: { data: { Info: { ID: '3EB0FF' } } }.to_json, headers: { 'Content-Type' => 'application/json' })

    Whatsapp::SendOnWhatsappService.new(message: message).perform

    expect(described_class).to have_received(:new).with(message: message)
    expect(contact_send).to have_been_requested
  end

  it 'counts a reaction as sent when the session accepts it, since its echo never reaches the inbox' do
    message.update!(content: '👍', content_attributes: { 'kz_interactive' => { 'type' => 'reaction', 'message_id' => '3EB0AA' } })
    stub_request(:post, 'http://evo.test/message/react')
      .to_return(status: 200, body: { data: { Info: { ID: '3EB0RR' } } }.to_json, headers: { 'Content-Type' => 'application/json' })

    expect { described_class.new(message: message).perform }.not_to have_enqueued_job(Whatsapp::HybridConfirmationJob)
    expect(message.reload.content_attributes).to include('hybrid_state' => 'sent', 'hybrid_transport_id' => '3EB0RR')
  end
end
