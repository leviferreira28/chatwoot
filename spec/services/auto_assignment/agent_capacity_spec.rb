require 'rails_helper'

RSpec.describe AutoAssignment::AgentCapacity do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:capacity) { described_class.new(account: account) }

  it 'keeps agents with no limit in any team' do
    team = create(:team, account: account)
    create(:team_member, team: team, user: agent)
    create(:conversation, account: account, inbox: inbox, assignee: agent, status: :open)

    expect(capacity.user_ids_below_limit([agent.id])).to eq([agent.id])
  end

  it 'counts open conversations of every team against the smallest limit' do
    create(:team_member, team: create(:team, account: account, distribution_config: { 'max_assignment_limit' => 5 }), user: agent)
    create(:team_member, team: create(:team, account: account, distribution_config: { 'max_assignment_limit' => 2 }), user: agent)
    create_list(:conversation, 2, account: account, inbox: inbox, assignee: agent, status: :open)

    expect(capacity.user_ids_below_limit([agent.id])).to be_empty
  end

  it 'applies the agent own limit in a team when it is smaller' do
    team = create(:team, account: account, distribution_config: { 'max_assignment_limit' => 5 })
    create(:team_member, team: team, user: agent, assignment_limit: 1)
    create(:conversation, account: account, inbox: inbox, assignee: agent, status: :open)

    expect(capacity.user_ids_below_limit([agent.id])).to be_empty
  end

  it 'does not count resolved conversations' do
    create(:team_member, team: create(:team, account: account, distribution_config: { 'max_assignment_limit' => 1 }), user: agent)
    create(:conversation, account: account, inbox: inbox, assignee: agent, status: :resolved)

    expect(capacity.user_ids_below_limit([agent.id])).to eq([agent.id])
  end
end
