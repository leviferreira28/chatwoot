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

  it 'fills the national holidays of this year and the next, and removes the upcoming ones when turned off' do
    travel_to Time.zone.local(2026, 12, 11, 12) do
      patch "#{url}/national", params: { enabled: true }, headers: admin.create_new_auth_token, as: :json

      expect(response.parsed_body['auto_national']).to be(true)
      holidays = account.team_holidays.where(automatic: true)
      expect(holidays.count).to eq(20)
      expect(holidays.find_by(date: '2027-03-26').name).to eq('Paixão de Cristo')

      holidays.find_by(date: '2026-12-25').destroy!
      Holidays::NationalFillJob.perform_now
      expect(account.team_holidays.exists?(date: '2026-12-25')).to be(false)

      patch "#{url}/national", params: { enabled: false }, headers: admin.create_new_auth_token, as: :json

      expect(account.team_holidays.where(automatic: true).pluck(:date).map(&:to_s)).to all(be < '2026-12-11')
    end
  end

  it 'keeps the state and the city of a municipal holiday' do
    post url, params: { team_holiday: { name: 'São João', all_day: true, date: '2027-06-24', holiday_scope: 'municipal',
                                        state: 'BA', city: 'Feira de Santana' } },
              headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body).to include('holiday_scope' => 'municipal', 'state' => 'BA', 'city' => 'Feira de Santana')

    post url, params: { team_holiday: { name: 'Sem cidade', all_day: true, date: '2027-06-24', holiday_scope: 'municipal', state: 'BA' } },
              headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'lists the cities of a state from IBGE' do
    stub_request(:get, 'https://servicodados.ibge.gov.br/api/v1/localidades/estados/BA/municipios')
      .to_return(status: 200, body: [{ nome: 'Serrinha' }, { nome: 'Feira de Santana' }].to_json,
                 headers: { 'Content-Type' => 'application/json' })

    get "#{url}/cities", params: { state: 'ba' }, headers: admin.create_new_auth_token

    expect(response.parsed_body['payload']).to eq(['Feira de Santana', 'Serrinha'])
  end
end
