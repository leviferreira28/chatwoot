require 'rails_helper'

RSpec.describe AutoAssignment::AgentAvailableTrigger do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account, enable_auto_assignment: true) }
  let(:manual_inbox) { create(:inbox, account: account, enable_auto_assignment: false) }

  before do
    create(:inbox_member, inbox: inbox, user: agent)
    create(:inbox_member, inbox: manual_inbox, user: agent)
    allow(AutoAssignment::AssignmentJob).to receive(:enqueue_for_inbox)
  end

  it "distributes the queue of every inbox of the agent, since each team turns its own distribution on" do
    described_class.new(account_id: account.id, user_id: agent.id).perform

    expect(AutoAssignment::AssignmentJob).to have_received(:enqueue_for_inbox).with(inbox.id).once
    expect(AutoAssignment::AssignmentJob).to have_received(:enqueue_for_inbox).with(manual_inbox.id).once
  end

  it 'runs when the agent goes back online' do
    account_user = agent.account_users.find_by(account: account)
    account_user.update!(availability: :busy)

    account_user.update!(availability: :online)

    expect(AutoAssignment::AssignmentJob).to have_received(:enqueue_for_inbox).with(inbox.id).once
  end
end
