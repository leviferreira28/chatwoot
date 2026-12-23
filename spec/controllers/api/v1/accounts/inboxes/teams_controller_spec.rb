require 'rails_helper'

RSpec.describe 'Inbox teams API', type: :request do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:team) { create(:team, account: account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/inboxes/#{inbox.id}/teams" }

  before { create(:team_member, team: team, user: agent) }

  it 'sets the teams that attend the channel and gives their members access' do
    patch url, params: { team_ids: [team.id] }, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['team_ids']).to eq([team.id])
    expect(inbox.reload.members).to contain_exactly(agent)
  end

  it 'removes every team with an empty list' do
    inbox.assign_teams([team.id])

    patch url, params: { team_ids: [] }, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(inbox.reload.members).to be_empty
  end

  it 'refuses a list that is not of ids' do
    patch url, params: { team_ids: 'all' }, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'is only for administrators' do
    patch url, params: { team_ids: [team.id] }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it 'lets the team form choose its channels' do
    team_url = "/api/v1/accounts/#{account.id}/teams/#{team.id}"
    patch team_url, params: { team: { name: 'suporte', inbox_ids: [inbox.id] } }, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['inbox_ids']).to eq([inbox.id])
    expect(inbox.reload.members).to contain_exactly(agent)
  end
end
