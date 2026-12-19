require 'rails_helper'

RSpec.describe 'Service reasons API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/service_reasons" }

  it 'creates, lists, updates and deletes a reason' do
    team = create(:team, account: account)

    post url, params: { service_reason: { name: 'segunda_via', description: 'Pedido de boleto', team_id: team.id,
                                          hubsoft_ticket_type_id: 45, auto_close: true } },
              headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:ok)
    id = response.parsed_body['id']

    get url, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['payload'].first).to include('name' => 'segunda_via', 'team_name' => team.name, 'auto_close' => true)

    patch "#{url}/#{id}", params: { service_reason: { active: false } }, headers: admin.create_new_auth_token, as: :json
    expect(account.service_reasons.find(id).active).to be(false)

    delete "#{url}/#{id}", headers: admin.create_new_auth_token, as: :json
    expect(account.service_reasons.count).to eq(0)
  end

  it 'refuses an invalid name' do
    post url, params: { service_reason: { name: 'boleto!' } }, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'imports the KzNet template' do
    post "#{url}/import_template", headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body['created']).to eq(27)
  end

  it 'refuses agents' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end
end
