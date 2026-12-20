require 'rails_helper'

describe Whatsapp::HybridEchoMatcher do
  let(:channel) { create(:channel_whatsapp, provider: 'whatsapp_cloud', sync_templates: false, validate_provider_config: false) }
  let(:inbox) { channel.inbox }
  let(:conversation) { create(:conversation, inbox: inbox, account: inbox.account) }

  it 'matches the echo of an automatic out-of-office message, instead of a second copy' do
    message = create(:message, conversation: conversation, inbox: inbox, account: inbox.account, message_type: :template,
                               content: 'Não estamos em horário de atendimento agora.',
                               content_attributes: { 'hybrid_state' => 'awaiting_echo' })

    claimed = described_class.new(inbox: inbox, conversations: Conversation.where(id: conversation.id),
                                  source_id: 'wamid.echo-1', content: message.content, media: false).claim

    expect(claimed).to be(true)
    expect(message.reload).to have_attributes(source_id: 'wamid.echo-1')
  end
end
