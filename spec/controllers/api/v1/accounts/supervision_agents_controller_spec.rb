require 'rails_helper'

RSpec.describe 'Supervision agents API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/supervision_agents" }

  it "gives each agent's open pause, last activity and today's numbers" do
    pause = create(:agent_pause, account: account, user: agent, reason_name: 'Almoço', started_at: 10.minutes.ago)
    last_seen = 2.minutes.ago
    UserSession.create!(user: agent, client_id: 'browser-1', last_activity_at: last_seen)
    create(:reporting_event, account: account, user: agent, name: 'conversation_resolved')
    create(:reporting_event, account: account, user: agent, name: 'first_response', value: 60)
    create(:reporting_event, account: account, user: agent, name: 'first_response', value: 120)
    create(:reporting_event, account: account, user: agent, name: 'conversation_resolved', created_at: 2.days.ago)

    get url, params: { timezone: 'America/Bahia' }, headers: admin.create_new_auth_token, as: :json

    row = response.parsed_body['payload'].find { |item| item['id'] == agent.id }
    expect(row).to include('resolved_today' => 1, 'avg_first_response_seconds' => 90, 'last_activity_at' => last_seen.to_i)
    expect(row['pause']).to include('id' => pause.id, 'reason_name' => 'Almoço')
    admin_row = response.parsed_body['payload'].find { |item| item['id'] == admin.id }
    expect(admin_row).to include('resolved_today' => 0, 'pause' => nil)
  end

  it 'is only for administrators' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end
end
