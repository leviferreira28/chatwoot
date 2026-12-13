require 'rails_helper'

RSpec.describe AutoAssignment::ResponseTimeout do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account, auto_assignment_config: { 'response_timeout_minutes' => 5 }) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, assignee: agent, status: :open) }
  # Loaded from the database like ResponseTimeoutJob does: a freshly created conversation keeps
  # display_id dirty (set by a DB trigger), and with_lock refuses records with pending changes
  let(:response_timeout) { described_class.new(conversation: Conversation.find(conversation.id)) }
  let(:assigned_at) { 10.minutes.ago }

  before do
    create(:inbox_member, inbox: inbox, user: agent)
    allow(AutoAssignment::AssignmentJob).to receive(:enqueue_for_inbox)
  end

  describe '#schedule' do
    it 'enqueues the timeout check after the configured minutes' do
      freeze_time do
        expect { response_timeout.schedule(agent) }
          .to have_enqueued_job(AutoAssignment::ResponseTimeoutJob)
          .with(conversation_id: conversation.id, agent_id: agent.id, assigned_at: Time.current)
          .at(5.minutes.from_now)
      end
    end

    it 'does nothing when the inbox has no timeout' do
      inbox.update!(auto_assignment_config: {})

      expect { response_timeout.schedule(agent) }.not_to have_enqueued_job(AutoAssignment::ResponseTimeoutJob)
    end
  end

  describe '#release_if_not_started' do
    before do
      conversation.update!(additional_attributes: { 'awaiting_accept' => { 'since' => 20.minutes.ago.to_i } })
    end

    it 'returns the conversation to the queue, remembers the agent and records the return' do
      response_timeout.release_if_not_started(agent_id: agent.id, assigned_at: assigned_at)

      expect(conversation.reload.assignee).to be_nil
      expect(response_timeout.skipped_agent_id).to eq(agent.id)
      expect(ConversationReturn.last).to have_attributes(conversation_id: conversation.id, user_id: agent.id, kind: 'timeout')
      expect(AutoAssignment::AssignmentJob).to have_received(:enqueue_for_inbox).with(inbox.id)
    end

    it 'keeps the assignment when the agent started the conversation' do
      conversation.accept!

      response_timeout.release_if_not_started(agent_id: agent.id, assigned_at: assigned_at)

      expect(conversation.reload.assignee).to eq(agent)
      expect(AutoAssignment::AssignmentJob).not_to have_received(:enqueue_for_inbox)
    end

    it 'keeps the assignment when the conversation was handed to the agent again after this timer' do
      conversation.update!(additional_attributes: { 'awaiting_accept' => { 'since' => 1.minute.ago.to_i } })

      response_timeout.release_if_not_started(agent_id: agent.id, assigned_at: assigned_at)

      expect(conversation.reload.assignee).to eq(agent)
    end

    it 'does nothing when the conversation was reassigned or resolved in the meantime' do
      other_agent = create(:user, account: account, role: :agent)
      conversation.update!(assignee: other_agent)

      response_timeout.release_if_not_started(agent_id: agent.id, assigned_at: assigned_at)

      expect(conversation.reload.assignee).to eq(other_agent)
      expect(AutoAssignment::AssignmentJob).not_to have_received(:enqueue_for_inbox)
    end
  end
end
