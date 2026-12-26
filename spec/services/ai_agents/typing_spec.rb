require 'rails_helper'

describe AiAgents::Typing do
  include_context 'with WhatsApp QR encryption'

  let(:account) { create(:account) }
  let(:official) do
    create(:channel_whatsapp, provider: 'whatsapp_cloud', sync_templates: false, validate_provider_config: false, account: account)
  end
  let(:contact) { create(:contact, account: account, phone_number: '+5575999990000') }

  def conversation_on(inbox)
    contact_inbox = create(:contact_inbox, contact: contact, inbox: inbox, source_id: '5575999990000')
    create(:conversation, account: account, inbox: inbox, contact: contact, contact_inbox: contact_inbox)
  end

  it "marks the customer's last message read with the typing indicator on the official API" do
    conversation = conversation_on(official.inbox)
    create(:message, conversation: conversation, message_type: :incoming, source_id: 'wamid.LAST')
    request = stub_request(:post, 'https://graph.facebook.com/v24.0/123456789/messages')
              .with(body: hash_including('status' => 'read', 'message_id' => 'wamid.LAST', 'typing_indicator' => { 'type' => 'text' }))

    described_class.new(conversation: conversation).show

    expect(request).to have_been_requested
  end

  it 'uses the official API in hybrid mode when the last message came through it, the session presence otherwise' do
    transport = create(:whatsapp_qr_connection, inbox: create(:channel_api, account: account, webhook_url: nil).inbox)
    official.assign_hybrid_transport!(transport.inbox)
    conversation = conversation_on(official.inbox)
    create(:message, conversation: conversation, message_type: :incoming, source_id: 'wamid.LAST')
    official_request = stub_request(:post, 'https://graph.facebook.com/v24.0/123456789/messages')
    described_class.new(conversation: conversation).show
    expect(official_request).to have_been_requested.once

    create(:message, conversation: conversation, message_type: :incoming, source_id: '3EB0SESSION')
    presence = stub_request(:post, 'http://evo-go.test/message/presence')
               .with(body: { number: '5575999990000', state: 'composing', isAudio: false }.to_json)

    with_modified_env(EVOLUTION_GO_URL: 'http://evo-go.test', EVOLUTION_GO_API_KEY: 'go-server-key') do
      described_class.new(conversation: conversation).show
    end

    expect(presence).to have_been_requested
    expect(official_request).to have_been_requested.once
  end

  it 'never gets in the way of the reply when WhatsApp fails' do
    conversation = conversation_on(official.inbox)
    create(:message, conversation: conversation, message_type: :incoming, source_id: 'wamid.LAST')
    stub_request(:post, 'https://graph.facebook.com/v24.0/123456789/messages').to_raise(Errno::ECONNRESET)

    expect { described_class.new(conversation: conversation).show }.not_to raise_error
  end
end
