require 'rails_helper'

RSpec.describe ConversationHold do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, assignee: agent, status: :open) }

  before do
    create(:inbox_member, user: agent, inbox: inbox)
    conversation.put_on_hold!(reason: 'Aguardando retorno externo', user: agent)
  end

  it 'ends the hold when the customer writes again' do
    create(:message, conversation: conversation, account: account, inbox: inbox, message_type: :incoming)

    expect(conversation.reload).not_to be_on_hold
  end

  it 'keeps the hold when the agent writes' do
    create(:message, conversation: conversation, account: account, inbox: inbox, message_type: :outgoing, sender: agent)

    expect(conversation.reload).to be_on_hold
  end

  it 'ends the hold when the conversation is resolved' do
    conversation.update!(status: :resolved)

    expect(conversation.reload).not_to be_on_hold
  end

  it 'does not count held conversations toward the assignment limit' do
    inbox.update!(auto_assignment_config: { 'max_assignment_limit' => 1 })

    expect(inbox.agent_ids_over_assignment_limit).to be_empty

    conversation.release_hold!

    expect(inbox.agent_ids_over_assignment_limit).to eq([agent.id])
  end

  it 'lists conversations without a hold' do
    other = create(:conversation, account: account, inbox: inbox)

    expect(Conversation.not_on_hold).to include(other)
    expect(Conversation.not_on_hold).not_to include(conversation)
  end
end
