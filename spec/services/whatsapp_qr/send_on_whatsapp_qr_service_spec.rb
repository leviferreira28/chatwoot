require 'rails_helper'

describe WhatsappQr::SendOnWhatsappQrService do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection) }
  let(:inbox) { connection.inbox }
  let(:contact) { create(:contact, account: inbox.account, phone_number: '+5575999990000') }
  let(:conversation) { create(:conversation, inbox: inbox, contact: contact) }
  # Created up front: creating an outgoing message already enqueues a SendReplyJob
  let!(:message) { create(:message, conversation: conversation, inbox: inbox, account: inbox.account, message_type: :outgoing, content: 'Olá!') }
  let(:json) { { 'Content-Type' => 'application/json' } }

  around do |example|
    with_modified_env(EVOLUTION_GO_URL: 'http://evo.test', EVOLUTION_GO_API_KEY: 'server-key') { example.run }
  end

  it 'sends the text to the contact number and keeps the WhatsApp id' do
    stub_request(:post, 'http://evo.test/send/text')
      .with(body: { number: '5575999990000', text: 'Olá!' }.to_json)
      .to_return(status: 200, body: { data: { Info: { ID: '3EB0CC' } } }.to_json, headers: json)

    described_class.new(message: message).perform

    expect(message.reload.source_id).to eq('3EB0CC')
  end

  it 'sends again later while the session is reconnecting, then gives up' do
    stub_request(:post, 'http://evo.test/send/text').to_return(status: 500, body: { error: 'Error: Connection Closed' }.to_json, headers: json)

    expect { described_class.new(message: message).perform }.to have_enqueued_job(SendReplyJob).with(message.id)
    expect(message.reload.status).not_to eq('failed')

    described_class.new(message: message).perform
    described_class.new(message: message).perform

    expect(message.reload).to have_attributes(status: 'failed', external_error: 'Error: Connection Closed')
    expect(message.content_attributes['whatsapp_qr_send_attempt']).to eq(2)
  end

  it 'does not send again after a timeout, which may have delivered it' do
    stub_request(:post, 'http://evo.test/send/text').to_timeout

    expect { described_class.new(message: message).perform }.not_to have_enqueued_job(SendReplyJob)
    expect(message.reload.status).to eq('failed')
  end

  it 'is what SendReplyJob uses for these inboxes' do
    allow(described_class).to receive(:new).and_return(instance_double(described_class, perform: true))

    SendReplyJob.perform_now(message.id)

    expect(described_class).to have_received(:new).with(message: message)
  end
end
