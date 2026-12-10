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

  around do |example|
    with_modified_env(EVOLUTION_GO_URL: 'http://evo.test', EVOLUTION_GO_API_KEY: 'server-key') { example.run }
  end

  before { official.assign_hybrid_transport!(transport.inbox) }

  after { Redis::Alfred.scan_each(match: 'MESSAGE_SOURCE_KEY::*') { |key| Redis::Alfred.delete(key) } }

  it 'sends through the unofficial session and waits for the echo' do
    evolution_send.with(body: { number: '5575999990000', text: 'Seu boleto está em dia' }.to_json, headers: { 'apikey' => transport.instance_token })
                  .to_return(status: 200, body: { message: 'success', data: { Info: { ID: '3EB0AA' } } }.to_json,
                             headers: { 'Content-Type' => 'application/json' })

    described_class.new(message: message).perform

    expect(message.reload.content_attributes).to include('hybrid_state' => 'awaiting_echo', 'hybrid_transport_id' => '3EB0AA')
    expect(message.source_id).to be_nil
  end

  it 'sends through the official API when the unofficial session fails inside the 24 hour window' do
    create(:message, conversation: conversation, account: official.account, inbox: official.inbox, message_type: :incoming)
    evolution_send.to_return(status: 500, body: { error: 'client not connected' }.to_json, headers: { 'Content-Type' => 'application/json' })
    official_send = stub_request(:post, %r{graph\.facebook\.com/.+/messages})
                    .to_return(status: 200, body: { messages: [{ id: 'wamid.official' }] }.to_json,
                               headers: { 'content-type' => 'application/json' })

    described_class.new(message: message).perform

    expect(official_send).to have_been_requested
    expect(message.reload).to have_attributes(source_id: 'wamid.official')
    expect(message.content_attributes['hybrid_state']).to eq('official_fallback')
  end

  it 'fails the message when the unofficial session fails outside the 24 hour window' do
    evolution_send.to_return(status: 500, body: { error: 'client not connected' }.to_json, headers: { 'Content-Type' => 'application/json' })

    described_class.new(message: message).perform

    expect(message.reload.status).to eq('failed')
    expect(message.external_error).to include('client not connected')
  end

  it 'takes the id of its echo instead of creating a copy of the message' do
    message.update!(content_attributes: { 'hybrid_state' => 'awaiting_echo' })
    echo_params = {
      phone_number: official.phone_number, object: 'whatsapp_business_account',
      entry: [{ changes: [{ field: 'smb_message_echoes', value: { message_echoes: [{
        from: official.phone_number.delete('+'), to: '5575999990000', id: 'wamid.hybrid-echo',
        timestamp: Time.current.to_i.to_s, text: { body: 'Seu boleto está em dia' }, type: 'text'
      }] } }] }]
    }.with_indifferent_access

    expect do
      Whatsapp::IncomingMessageWhatsappCloudService.new(inbox: official.inbox, params: echo_params, outgoing_echo: true).perform
    end.not_to change(Message, :count)

    expect(message.reload.source_id).to eq('wamid.hybrid-echo')
    expect(message.content_attributes['hybrid_state']).to eq('sent')
  end

  it 'is used for session messages of an official inbox in hybrid mode, outside the 24 hour window too' do
    allow(described_class).to receive(:new).and_call_original
    evolution_send.to_return(status: 200, body: { data: { Info: { ID: '3EB0BB' } } }.to_json, headers: { 'Content-Type' => 'application/json' })

    Whatsapp::SendOnWhatsappService.new(message: message).perform

    expect(described_class).to have_received(:new).with(message: message)
    expect(message.reload.status).not_to eq('failed')
  end
end
