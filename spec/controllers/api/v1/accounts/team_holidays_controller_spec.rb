require 'rails_helper'

RSpec.describe 'Team holidays API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:team) { create(:team, account: account) }
  let(:url) { "/api/v1/accounts/#{account.id}/team_holidays" }

  it 'creates an all-day holiday and a holiday period' do
    post url, params: { team_holiday: { name: 'Natal', all_day: true, date: '2026-12-25' } },
              headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to include('name' => 'Natal', 'team_id' => nil, 'date' => '2026-12-25')

    post url, params: { team_holiday: { name: 'Véspera', all_day: false, team_id: team.id,
                                        starts_at: '2026-12-24T12:00:00-03:00', ends_at: '2026-12-24T23:59:00-03:00' } },
              headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to include('team_name' => team.name, 'date' => nil)

    get url, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['payload'].pluck('name')).to eq(%w[Véspera Natal])
  end

  it 'rejects a period that ends before it starts' do
    post url, params: { team_holiday: { name: 'Errado', all_day: false,
                                        starts_at: '2026-12-24T18:00:00-03:00', ends_at: '2026-12-24T12:00:00-03:00' } },
              headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'rejects a team from another account' do
    other_team = create(:team, account: create(:account))
    post url, params: { team_holiday: { name: 'Natal', all_day: true, date: '2026-12-25', team_id: other_team.id } },
              headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'is only available to administrators' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it 'deletes a holiday' do
    holiday = TeamHoliday.create!(account: account, name: 'Natal', all_day: true, date: Date.new(2026, 12, 25))

    delete "#{url}/#{holiday.id}", headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:success)
    expect(TeamHoliday.exists?(holiday.id)).to be(false)
  end
end
