require 'rails_helper'

RSpec.describe 'Live monitor API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:supervisor) { create(:user, account: account, role: :agent) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:outsider) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:support) { create(:team, account: account, name: 'Suporte') }
  let(:sales) { create(:team, account: account, name: 'Comercial') }
  let(:url) { "/api/v1/accounts/#{account.id}/live_monitor" }

  before do
    group = create(:permission_group, account: account, permissions: %w[monitor_team])
    account.account_users.find_by(user: supervisor).update!(permission_group: group)
    create(:team_member, team: support, user: supervisor)
    create(:team_member, team: support, user: agent)
    create(:team_member, team: sales, user: outsider)
  end

  def conversation_for(team:, assignee: nil)
    create(:conversation, account: account, inbox: inbox, team: team, assignee: assignee, status: :open)
  end

  describe 'GET /live_monitor' do
    it 'shows a team supervisor only their teams, members and conversations' do
      mine = conversation_for(team: support, assignee: agent)
      waiting = conversation_for(team: support)
      conversation_for(team: sales, assignee: outsider)
      pause = create(:agent_pause, account: account, user: agent, reason_name: 'Almoço', started_at: 5.minutes.ago)

      get url, params: { timezone: 'America/Bahia' }, headers: supervisor.create_new_auth_token, as: :json

      expect(response).to have_http_status(:ok)
      body = response.parsed_body
      expect(body['teams'].pluck('id')).to eq([support.id])
      expect(body['teams'].first).to include('waiting' => 1, 'member_ids' => contain_exactly(supervisor.id, agent.id))
      expect(body['agents'].pluck('id')).to contain_exactly(supervisor.id, agent.id)
      expect(body['agents'].find { |row| row['id'] == agent.id }['pause']).to include('id' => pause.id)
      expect(body['conversations'].pluck('id')).to contain_exactly(mine.display_id, waiting.display_id)
    end

    it 'brings the latest message of each conversation, without private notes' do
      conversation = conversation_for(team: support, assignee: agent)
      create(:message, conversation: conversation, account: account, inbox: inbox, message_type: :incoming, content: 'Sem sinal')
      create(:message, conversation: conversation, account: account, inbox: inbox, message_type: :outgoing, content: 'Nota', private: true)

      get url, headers: supervisor.create_new_auth_token, as: :json

      expect(response.parsed_body['conversations'].first['last_message']).to include('content' => 'Sem sinal', 'incoming' => true)
    end

    it 'shows an administrator the whole account' do
      conversation_for(team: support)
      conversation_for(team: sales, assignee: outsider)

      get url, headers: admin.create_new_auth_token, as: :json

      expect(response.parsed_body['teams'].pluck('id')).to contain_exactly(support.id, sales.id)
      expect(response.parsed_body['conversations'].size).to eq(2)
    end

    it 'is closed to agents who supervise no team' do
      get url, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'POST /live_monitor/transfer' do
    it 'moves the conversations of the supervised team to another agent' do
      conversation = conversation_for(team: support, assignee: agent)

      post "#{url}/transfer", params: { conversation_ids: [conversation.display_id], target: 'agent', agent_id: outsider.id },
                              headers: supervisor.create_new_auth_token, as: :json

      expect(response).to have_http_status(:ok)
      expect(conversation.reload.assignee).to eq(outsider)
    end

    it 'returns the conversations to the queue and records the return' do
      conversation = conversation_for(team: support, assignee: agent)

      expect do
        post "#{url}/transfer", params: { conversation_ids: [conversation.display_id], target: 'queue' },
                                headers: supervisor.create_new_auth_token, as: :json
      end.to change(ConversationReturn, :count).by(1)

      expect(conversation.reload.assignee).to be_nil
    end

    it 'leaves alone conversations outside the supervised teams' do
      other = conversation_for(team: sales, assignee: outsider)

      post "#{url}/transfer", params: { conversation_ids: [other.display_id], target: 'agent', agent_id: agent.id },
                              headers: supervisor.create_new_auth_token, as: :json

      expect(other.reload.assignee).to eq(outsider)
    end

    it 'needs a valid target' do
      conversation = conversation_for(team: support, assignee: agent)

      post "#{url}/transfer", params: { conversation_ids: [conversation.display_id], target: 'agent' },
                              headers: supervisor.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'POST /live_monitor/end_pause' do
    it 'ends the pause of an agent of the supervised team' do
      pause = create(:agent_pause, account: account, user: agent, reason_name: 'Almoço', started_at: 5.minutes.ago)

      post "#{url}/end_pause", params: { agent_id: agent.id }, headers: supervisor.create_new_auth_token, as: :json

      expect(response).to have_http_status(:ok)
      expect(pause.reload.ended_by).to eq(supervisor)
    end

    it 'does not end the pause of an agent of another team' do
      pause = create(:agent_pause, account: account, user: outsider, reason_name: 'Almoço', started_at: 5.minutes.ago)

      post "#{url}/end_pause", params: { agent_id: outsider.id }, headers: supervisor.create_new_auth_token, as: :json

      expect(response).to have_http_status(:not_found)
      expect(pause.reload.ended_at).to be_nil
    end
  end

  describe 'GET /live_monitor/messages' do
    it 'reads a conversation of the supervised team' do
      conversation = conversation_for(team: support, assignee: agent)
      create(:message, conversation: conversation, account: account, inbox: inbox, content: 'Minha internet caiu')

      get "#{url}/messages", params: { conversation_id: conversation.display_id }, headers: supervisor.create_new_auth_token, as: :json

      expect(response.parsed_body['payload'].pluck('content')).to include('Minha internet caiu')
    end
  end

  describe 'POST /live_monitor/distribute' do
    it 'hands out the waiting conversations of the team' do
      conversation_for(team: support)
      allow(AutoAssignment::AssignmentJob).to receive(:enqueue_for_inbox)

      post "#{url}/distribute", params: { team_id: support.id }, headers: supervisor.create_new_auth_token, as: :json

      expect(AutoAssignment::AssignmentJob).to have_received(:enqueue_for_inbox).with(inbox.id)
    end
  end
end
