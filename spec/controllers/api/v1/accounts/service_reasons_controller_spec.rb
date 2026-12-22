require 'rails_helper'

RSpec.describe 'Service reasons API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/service_reasons" }

  it 'creates, lists, updates and deletes a reason' do
    team = create(:team, account: account)

    post url, params: { service_reason: { name: 'segunda_via', description: 'Pedido de boleto', team_id: team.id,
                                          hubsoft_ticket_type_id: 45, auto_close: true, priority: 'low' } },
              headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:ok)
    id = response.parsed_body['id']

    get url, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['payload'].first).to include('name' => 'segunda_via', 'team_name' => team.name, 'auto_close' => true,
                                                                   'priority' => 'low')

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
    expect(account.service_reasons.find_by(name: 'sem_acesso').priority).to eq('high')
  end

  it 'refuses an unknown priority' do
    post url, params: { service_reason: { name: 'teste', priority: 'maxima' } }, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  describe 'HubSoft lists' do
    let(:base) { 'https://api.kznet.hubsoft.com.br' }

    around do |example|
      key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('hubsoft-setting-test-key-32-byte')])
      ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
    end

    before do
      account.create_hubsoft_setting!(base_url: base, client_id: '89', client_secret: 'secret', username: 'api@kznet', password: 'pass')
      stub_request(:post, "#{base}/oauth/token").to_return(status: 200, body: { access_token: 'tok', expires_in: 2_592_000 }.to_json,
                                                           headers: { 'Content-Type' => 'application/json' })
      stub_request(:get, "#{base}/api/v1/integracao/configuracao/tipo_atendimento")
        .to_return(status: 200, body: { tipos_atendimento: [{ id_tipo_atendimento: 29, descricao: 'INTERNET LENTA' }] }.to_json,
                   headers: { 'Content-Type' => 'application/json' })
    end

    it 'lists the atendimento and service order types' do
      stub_request(:get, "#{base}/api/v1/integracao/configuracao/tipo_ordem_servico")
        .to_return(status: 200, body: { tipo_ordem_servicos: [{ id_tipo_ordem_servico: 32, descricao: 'VISITA TECNICA' }] }.to_json,
                   headers: { 'Content-Type' => 'application/json' })

      get "#{url}/hubsoft_options", headers: admin.create_new_auth_token, as: :json

      expect(response.parsed_body).to eq('ticket_types' => [{ 'id' => 29, 'name' => 'INTERNET LENTA' }],
                                         'order_types' => [{ 'id' => 32, 'name' => 'VISITA TECNICA' }])
    end

    it 'leaves a list HubSoft refuses empty' do
      stub_request(:get, "#{base}/api/v1/integracao/configuracao/tipo_ordem_servico").to_return(status: 404, body: '{}')

      get "#{url}/hubsoft_options", headers: admin.create_new_auth_token, as: :json

      expect(response.parsed_body['order_types']).to eq([])
      expect(response.parsed_body['ticket_types'].size).to eq(1)
    end
  end

  it 'refuses agents' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end
end
