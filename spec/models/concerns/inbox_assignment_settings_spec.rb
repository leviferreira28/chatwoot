require 'rails_helper'

RSpec.describe InboxAssignmentSettings do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }

  describe 'validations' do
    it 'accepts positive limits, timeouts and known distribution modes' do
      inbox.auto_assignment_config = {
        'max_assignment_limit' => 3, 'response_timeout_minutes' => '5', 'consecutive_assignment_limit' => 2, 'distribution_mode' => 'score'
      }

      expect(inbox).to be_valid
    end

    it 'accepts blank settings' do
      inbox.auto_assignment_config = { 'max_assignment_limit' => nil, 'response_timeout_minutes' => '', 'distribution_mode' => nil }

      expect(inbox).to be_valid
    end

    it 'rejects a limit or timeout that is not a positive integer' do
      inbox.auto_assignment_config = { 'max_assignment_limit' => 0, 'response_timeout_minutes' => 'abc' }

      expect(inbox).not_to be_valid
      expect(inbox.errors[:auto_assignment_config]).to include(
        'max_assignment_limit must be greater than 0',
        'response_timeout_minutes must be greater than 0'
      )
    end

    it 'rejects an unknown distribution mode' do
      inbox.auto_assignment_config = { 'distribution_mode' => 'random' }

      expect(inbox).not_to be_valid
      expect(inbox.errors[:auto_assignment_config]).to include('distribution_mode is invalid')
    end
  end

  describe '#agent_ids_over_assignment_limit' do
    let(:busy_agent) { create(:user, account: account, role: :agent) }
    let(:free_agent) { create(:user, account: account, role: :agent) }

    before do
      create_list(:conversation, 2, inbox: inbox, assignee: busy_agent, status: :open)
      create(:conversation, inbox: inbox, assignee: free_agent, status: :open)
      create(:conversation, inbox: inbox, assignee: free_agent, status: :resolved)
    end

    it 'returns agents whose open conversations reached the limit' do
      inbox.update!(auto_assignment_config: { 'max_assignment_limit' => 2 })

      expect(inbox.agent_ids_over_assignment_limit).to contain_exactly(busy_agent.id)
    end

    it 'returns no agents when no limit is configured' do
      expect(inbox.agent_ids_over_assignment_limit).to eq([])
    end
  end
end
