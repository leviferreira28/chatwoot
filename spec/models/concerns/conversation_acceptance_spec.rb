require 'rails_helper'

RSpec.describe ConversationAcceptance do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:supervisor) { create(:user, account: account, role: :administrator) }
  let(:inbox) { create(:inbox, account: account, auto_assignment_config: { 'response_timeout_minutes' => 5 }) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, assignee: nil, status: :open) }

  before do
    create(:inbox_member, user: agent, inbox: inbox)
  end

  after { Current.reset }

  it 'waits for a transferred conversation to be started, without the timer by default' do
    Current.user = supervisor

    expect { conversation.update!(assignee: agent) }.not_to have_enqueued_job(AutoAssignment::ResponseTimeoutJob)
    expect(conversation.reload).to be_awaiting_accept
    expect(conversation.additional_attributes['awaiting_accept']).to include('via' => 'transfer')
  end

  it 'times transferred conversations too when the inbox asks for it' do
    inbox.update!(auto_assignment_config: { 'response_timeout_minutes' => 5, 'accept_timeout_on_transfer' => true })
    Current.user = supervisor

    expect { conversation.update!(assignee: agent) }.to have_enqueued_job(AutoAssignment::ResponseTimeoutJob)
  end

  it 'times a conversation the distribution hands over, with the deadline for the countdown' do
    Current.executed_by = inbox

    freeze_time do
      expect { conversation.update!(assignee: agent) }.to have_enqueued_job(AutoAssignment::ResponseTimeoutJob)
      expect(conversation.reload.additional_attributes['awaiting_accept'])
        .to include('via' => 'distribution', 'expires_at' => 5.minutes.from_now.to_i)
    end
  end

  it 'needs no start when the agent takes the conversation' do
    Current.user = agent

    conversation.update!(assignee: agent)

    expect(conversation.reload).not_to be_awaiting_accept
  end

  it 'counts a reply from the agent as starting it' do
    conversation.update!(assignee: agent)

    create(:message, conversation: conversation, account: account, inbox: inbox, message_type: :outgoing, sender: agent)

    expect(conversation.reload).not_to be_awaiting_accept
  end

  it 'keeps waiting after a private note' do
    conversation.update!(assignee: agent)

    create(:message, conversation: conversation, account: account, inbox: inbox, message_type: :outgoing, sender: agent, private: true)

    expect(conversation.reload).to be_awaiting_accept
  end

  it 'stops waiting when the conversation is resolved or leaves the agent' do
    conversation.update!(assignee: agent)
    conversation.update!(status: :resolved)

    expect(conversation.reload).not_to be_awaiting_accept

    conversation.update!(status: :open, assignee: nil)
    expect(conversation.reload).not_to be_awaiting_accept
  end
end
