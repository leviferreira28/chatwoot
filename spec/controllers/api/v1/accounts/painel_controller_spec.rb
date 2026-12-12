require 'rails_helper'

RSpec.describe 'Painel API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:team) { create(:team, account: account, name: 'suporte') }
  let(:base_url) { "/api/v1/accounts/#{account.id}/painel" }
  let(:period) { { since: 1.day.ago.to_i, until: 1.minute.from_now.to_i, timezone: 'America/Bahia' } }

  before do
    create(:inbox_member, inbox: inbox, user: agent)
    # An assignee outside the conversation's team is dropped on save
    create(:team_member, team: team, user: agent)
    received = create(:conversation, account: account, inbox: inbox, assignee: agent, team: team)
    create(:message, conversation: received, account: account, inbox: inbox, message_type: :incoming)
    started = create(:conversation, account: account, inbox: inbox, assignee: admin)
    create(:message, conversation: started, account: account, inbox: inbox, message_type: :outgoing, sender: admin)
    create(:reporting_event, account: account, name: 'first_response', value: 120, user: agent, conversation: received, inbox: inbox)
  end

  describe 'GET /painel' do
    it 'sums up the period for administrators' do
      get base_url, params: period, headers: admin.create_new_auth_token

      expect(response).to have_http_status(:ok)
      body = response.parsed_body
      expect(body['summary']).to include('total' => 2, 'outbound' => 1, 'inbound' => 1, 'first_response_seconds' => 120)
      expect(body['previous']['total']).to eq(0)
      expect(body['by_team']).to include(include('name' => 'suporte', 'count' => 1))
      expect(body['agents'].pluck('id')).to include(agent.id, admin.id)
    end

    it 'shows agents only their own conversations' do
      get base_url, params: period, headers: agent.create_new_auth_token

      body = response.parsed_body
      expect(body['summary']).to include('total' => 1, 'inbound' => 1)
      expect(body['agents']).to eq([])
    end

    it 'splits the conversations between the AI agents and the humans, per bot' do
      bot = create(:agent_bot, account: account, name: 'IA Financeiro')
      ai_only = create(:conversation, account: account, inbox: inbox, status: :resolved)
      create(:message, conversation: ai_only, account: account, inbox: inbox, message_type: :outgoing, sender: bot)
      handed_over = create(:conversation, account: account, inbox: inbox, assignee: admin)
      create(:message, conversation: handed_over, account: account, inbox: inbox, message_type: :outgoing, sender: bot)
      create(:message, conversation: handed_over, account: account, inbox: inbox, message_type: :outgoing, sender: admin)
      create(:message, conversation: ai_only, account: account, inbox: inbox, message_type: :outgoing, sender: admin, private: true)

      get base_url, params: period, headers: admin.create_new_auth_token

      ai_human = response.parsed_body['ai_human']
      expect(ai_human['totals']).to eq('ai_only' => 1, 'ai_only_resolved' => 1, 'ai_to_human' => 1, 'human_only' => 1)
      expect(ai_human['bots']).to eq([{ 'id' => bot.id, 'name' => 'IA Financeiro', 'messages' => 2, 'conversations' => 2,
                                        'ai_only' => 1, 'ai_only_resolved' => 1, 'ai_to_human' => 1 }])
    end

    it 'leaves the AI split out for agents' do
      get base_url, params: period, headers: agent.create_new_auth_token

      expect(response.parsed_body['ai_human']).to be_nil
    end

    it 'rejects a period longer than 92 days' do
      get base_url, params: { since: 100.days.ago.to_i, until: Time.current.to_i }, headers: admin.create_new_auth_token

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'GET /painel/home' do
    it 'shows what needs the agent now' do
      create(:conversation, account: account, inbox: inbox, assignee: nil, status: :open)
      create(:conversation, account: account, inbox: inbox, assignee: nil, status: :pending)

      get "#{base_url}/home", params: { timezone: 'America/Bahia' }, headers: agent.create_new_auth_token

      expect(response.parsed_body).to include('my_open' => 1, 'waiting' => 1, 'automation' => 1, 'resolved_today' => 0)
      expect(response.parsed_body).not_to have_key('online_agents')
    end
  end
end
