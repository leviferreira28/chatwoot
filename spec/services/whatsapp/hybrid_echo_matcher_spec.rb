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

  def claim_echo(source_id, content)
    described_class.new(inbox: inbox, conversations: Conversation.where(id: conversation.id),
                        source_id: source_id, content: content, media: false).claim
  end

  it 'finds the message among the newest of a busy conversation' do
    create_list(:message, 25, conversation: conversation, inbox: inbox, account: inbox.account, message_type: :outgoing,
                              content: 'antiga', content_attributes: { 'hybrid_state' => 'sent' })
    message = create(:message, conversation: conversation, inbox: inbox, account: inbox.account, message_type: :outgoing,
                               content: 'Enviei a sua fatura', content_attributes: { 'hybrid_state' => 'awaiting_echo' })

    expect(claim_echo('wamid.echo-2', 'Enviei a sua fatura')).to be(true)
    expect(message.reload.source_id).to eq('wamid.echo-2')
  end

  it 'takes WhatsApp italic for our bold when comparing the text' do
    message = create(:message, conversation: conversation, inbox: inbox, account: inbox.account, message_type: :outgoing,
                               content: 'Vencimento em *11/12/2026*', content_attributes: { 'hybrid_state' => 'awaiting_echo' })

    expect(claim_echo('wamid.echo-3', 'Vencimento em _11/12/2026_')).to be(true)
    expect(message.reload.source_id).to eq('wamid.echo-3')
  end
end
