require 'rails_helper'

RSpec.describe 'Agent Pauses API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:pause_reason) { create(:pause_reason, account: account, name: 'Almoço') }
  let(:base_url) { "/api/v1/accounts/#{account.id}/agent_pauses" }

  describe 'POST /agent_pauses' do
    it 'starts a pause for the current agent' do
      post base_url, params: { pause_reason_id: pause_reason.id }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body['reason_name']).to eq('Almoço')
      expect(AgentPause.open.where(user: agent).count).to eq(1)
    end

    it 'starts a pause with the reason the agent wrote under Outro' do
      post base_url, params: { other_reason: ' Reunião com o técnico ' }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      pause = AgentPause.open.find_by(user: agent)
      expect(pause.reason_name).to eq('Reunião com o técnico')
      expect(pause.pause_reason_id).to be_nil
      expect(pause.max_duration_minutes).to be_nil
    end

    it 'rejects a pause without a reason' do
      post base_url, params: { other_reason: '  ' }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(AgentPause.open.where(user: agent)).to be_empty
    end

    it 'rejects an inactive reason' do
      pause_reason.update!(active: false)

      post base_url, params: { pause_reason_id: pause_reason.id }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:not_found)
    end

    it 'pauses only the teams the agent picked' do
      team = create(:team, account: account)
      create(:team_member, team: team, user: agent)

      post base_url, params: { pause_reason_id: pause_reason.id, team_ids: [team.id] }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body['team_ids']).to eq([team.id])
    end

    it 'rejects a team the agent does not belong to' do
      team = create(:team, account: account)

      post base_url, params: { pause_reason_id: pause_reason.id, team_ids: [team.id] }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(AgentPause.open.where(user: agent)).to be_empty
    end
  end

  describe 'GET /agent_pauses/current' do
    it 'returns the open pause of the current agent' do
      pause = create(:agent_pause, account: account, user: agent, pause_reason: pause_reason)

      get "#{base_url}/current", headers: agent.create_new_auth_token, as: :json

      expect(response.parsed_body['id']).to eq(pause.id)
    end

    it 'returns no content when the agent is not paused' do
      get "#{base_url}/current", headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:no_content)
    end
  end

  describe 'POST /agent_pauses/:id/finish' do
    let!(:pause) { create(:agent_pause, account: account, user: agent, pause_reason: pause_reason) }

    it 'lets the agent end their own pause' do
      post "#{base_url}/#{pause.id}/finish", headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(pause.reload.ended_by).to eq(agent)
    end

    it 'lets an administrator end the pause of an agent' do
      post "#{base_url}/#{pause.id}/finish", headers: admin.create_new_auth_token, as: :json

      expect(pause.reload.ended_by).to eq(admin)
    end

    it 'does not let another agent end the pause' do
      other_agent = create(:user, account: account, role: :agent)

      post "#{base_url}/#{pause.id}/finish", headers: other_agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unauthorized)
      expect(pause.reload.ended_at).to be_nil
    end
  end

  describe 'GET /agent_pauses' do
    let!(:recent_pause) { create(:agent_pause, account: account, user: agent, pause_reason: pause_reason, started_at: 1.day.ago) }

    before { create(:agent_pause, account: account, pause_reason: pause_reason, started_at: 20.days.ago) }

    it 'lists pauses in the requested period for administrators' do
      get base_url, params: { since: 2.days.ago.to_i, until: Time.current.to_i }, headers: admin.create_new_auth_token

      expect(response.parsed_body['payload'].pluck('id')).to eq([recent_pause.id])
    end

    it 'rejects a period longer than 92 days' do
      get base_url, params: { since: 100.days.ago.to_i, until: Time.current.to_i }, headers: admin.create_new_auth_token

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'is not available to agents' do
      get base_url, headers: agent.create_new_auth_token

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'GET /agent_pauses/active' do
    it 'lists agents currently on pause for administrators' do
      open_pause = create(:agent_pause, account: account, user: agent, pause_reason: pause_reason)

      get "#{base_url}/active", headers: admin.create_new_auth_token

      expect(response.parsed_body['payload'].pluck('id')).to eq([open_pause.id])
    end
  end
end
