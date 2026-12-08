require 'rails_helper'

RSpec.describe AutoAssignment::ConsecutiveAssignmentTracker do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account, auto_assignment_config: { 'consecutive_assignment_limit' => 2 }) }
  let(:tracker) { described_class.new(inbox: inbox) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:other_agent) { create(:user, account: account, role: :agent) }
  let(:agent_member) { create(:inbox_member, inbox: inbox, user: agent) }
  let(:other_member) { create(:inbox_member, inbox: inbox, user: other_agent) }

  after { Redis::Alfred.delete(format(Redis::Alfred::AUTO_ASSIGNMENT_STREAK_KEY, inbox_id: inbox.id)) }

  describe '#track' do
    it 'counts assignments in a row and restarts when another agent is assigned' do
      tracker.track(agent)
      tracker.track(agent)
      expect(tracker.current_streak).to eq([agent.id, 2])

      tracker.track(other_agent)
      expect(tracker.current_streak).to eq([other_agent.id, 1])
    end
  end

  describe '#filter_agents' do
    it 'keeps the agent on a streak below the limit' do
      tracker.track(agent)

      expect(tracker.filter_agents([agent_member, other_member])).to contain_exactly(agent_member, other_member)
    end

    it 'drops the agent on a streak once the limit is reached' do
      2.times { tracker.track(agent) }

      expect(tracker.filter_agents([agent_member, other_member])).to contain_exactly(other_member)
    end

    it 'keeps the agent when nobody else is available' do
      2.times { tracker.track(agent) }

      expect(tracker.filter_agents([agent_member])).to contain_exactly(agent_member)
    end

    it 'does nothing when the inbox has no limit' do
      inbox.update!(auto_assignment_config: {})
      3.times { tracker.track(agent) }

      expect(tracker.filter_agents([agent_member, other_member])).to contain_exactly(agent_member, other_member)
    end
  end
end
