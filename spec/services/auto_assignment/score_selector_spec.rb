require 'rails_helper'

RSpec.describe AutoAssignment::ScoreSelector do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:selector) { described_class.new(inbox: inbox) }
  let(:bruno) { create(:user, account: account, role: :agent) }
  let(:maria) { create(:user, account: account, role: :agent) }
  let!(:bruno_member) { create(:inbox_member, inbox: inbox, user: bruno) }
  let!(:maria_member) { create(:inbox_member, inbox: inbox, user: maria) }

  def resolve_today(agent, count)
    create_list(:reporting_event, count, account: account, inbox: inbox, user: agent, name: 'conversation_resolved')
  end

  describe '#select_agent' do
    it 'picks the agent with the lowest score (open = 1 point, resolved today = 2 points)' do
      # Bruno: 5 resolved (10) + 3 open (3) = 13. Maria: 2 resolved (4) + 5 open (5) = 9.
      resolve_today(bruno, 5)
      create_list(:conversation, 3, inbox: inbox, assignee: bruno, status: :open)
      resolve_today(maria, 2)
      create_list(:conversation, 5, inbox: inbox, assignee: maria, status: :open)

      expect(selector.scores_by_user_id([bruno.id, maria.id])).to eq(bruno.id => 13, maria.id => 9)
      expect(selector.select_agent([bruno_member, maria_member])).to eq(maria)
    end

    it 'ignores resolutions from previous days and other inboxes' do
      create(:reporting_event, account: account, inbox: inbox, user: bruno, name: 'conversation_resolved', created_at: 2.days.ago)
      create(:reporting_event, account: account, inbox: create(:inbox, account: account), user: bruno, name: 'conversation_resolved')
      create(:conversation, inbox: inbox, assignee: maria, status: :open)

      expect(selector.select_agent([bruno_member, maria_member])).to eq(bruno)
    end

    it 'returns nil when no agents are available' do
      expect(selector.select_agent([])).to be_nil
    end
  end
end
