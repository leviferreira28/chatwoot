require 'rails_helper'

describe WhatsappQr::RevokeMessageJob do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, provider: 'zapo') }
  let(:inbox) { connection.inbox }
  let(:contact) { create(:contact, account: inbox.account, phone_number: '+5575999990000') }
  let(:conversation) { create(:conversation, inbox: inbox, contact: contact) }
  let(:agent) { create(:user, account: inbox.account, role: :agent) }
  let(:base) { "http://zapo.test/instances/#{connection.instance_id}" }
  let(:json) { { 'Content-Type' => 'application/json' } }

  around do |example|
    with_modified_env(ZAPO_URL: 'http://zapo.test', ZAPO_API_KEY: 'zapo-key') { example.run }
  end

  it 'deletes for everyone on WhatsApp the message an agent deleted' do
    message = create(:message, conversation: conversation, inbox: inbox, account: inbox.account, message_type: :outgoing,
                               source_id: '3EB0OUT', content: 'Oops')
    request = stub_request(:post, "#{base}/send/revoke").with(body: { number: '5575999990000', message_id: '3EB0OUT' }.to_json)
                                                        .to_return(status: 200, body: { id: 'R1' }.to_json, headers: json)

    expect { message.mark_deleted!(by: agent) }.to have_enqueued_job(described_class).with(message.id)
    described_class.perform_now(message.id)

    expect(request).to have_been_requested
    expect(message.reload.content).to eq('Oops')
  end

  it 'marks the message the customer deleted on WhatsApp' do
    message = create(:message, conversation: conversation, inbox: inbox, account: inbox.account, message_type: :incoming,
                               source_id: '3EB0IN', content: 'Oi')

    WhatsappQr::WebhookEventJob.perform_now(connection.id, { 'event' => 'revoked', 'data' => { 'id' => '3EB0IN' } })

    expect(message.reload.content_attributes).to include('deleted' => true, 'deleted_by' => 'contact')
  end
end
