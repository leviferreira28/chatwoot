require 'rails_helper'

RSpec.describe AutoAssignment::ResponseTimeoutJob do
  let(:account) { create(:account, locale: 'pt_BR') }
  let(:inbox) { create(:inbox, account: account, auto_assignment_config: { 'response_timeout_minutes' => 5 }) }
  let(:agent) { create(:user, account: account, role: :agent, name: 'Levi') }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, assignee: agent, status: :open) }

  before do
    create(:inbox_member, inbox: inbox, user: agent)
    allow(AutoAssignment::AssignmentJob).to receive(:enqueue_for_inbox)
    conversation.update!(additional_attributes: { 'awaiting_accept' => { 'since' => 20.minutes.ago.to_i } })
  end

  it "writes the return note in the account's language" do
    I18n.with_locale(:en) do
      described_class.perform_now(conversation_id: conversation.id, agent_id: agent.id, assigned_at: 10.minutes.ago)
    end

    expected = I18n.t('conversations.queue_return.timeout_activity', agent: agent.available_name, locale: :pt_BR)
    expect(conversation.messages.activity.pluck(:content)).to include(expected)
  end
end
