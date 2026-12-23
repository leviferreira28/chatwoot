require 'rails_helper'

RSpec.describe 'Agent tools API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/agent_tools" }
  let(:client) { instance_double(Hubsoft::Client) }

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('hubsoft-setting-test-key-32-byte')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  before do
    account.create_hubsoft_setting!(base_url: 'https://api.kznet.hubsoft.com.br', client_id: '89', client_secret: 'secret',
                                    username: 'api@kznet', password: 'pass')
    allow(Hubsoft::Client).to receive(:new).and_return(client)
  end

  it 'lists the tools with their switches and the settings with defaults, only to administrators' do
    get url, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)

    get url, headers: admin.create_new_auth_token, as: :json
    body = response.parsed_body
    expect(body['tools'].pluck('name')).to include('obter_cliente_telefone', 'enviar_login_kzplay')
    expect(body['tools'].find { |tool| tool['name'] == 'reiniciar_cpe' }).to include('changes_data' => true, 'enabled' => true, 'available' => true)
    expect(body['config']).to include('desbloqueio_dias' => 2)
  end

  it 'turns a tool off and saves a number, refusing one out of range' do
    patch "#{url}/settings", params: { disabled_tools: ['reiniciar_cpe'], config: { desbloqueio_dias: '4' } },
                             headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['config']['desbloqueio_dias']).to eq(4)
    expect(AgentToolSetting.for(account).enabled?('reiniciar_cpe')).to be(false)

    patch "#{url}/settings", params: { config: { desbloqueio_dias: '99' } }, headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'saves the contract model of each kind of term with its fixed values, refusing an unknown kind' do
    models = { scm: { modelo: 'tpl-scm', nome: 'Termo SCM', fixos: { '{{versao_contrato_scm}}' => 'SCM-2024.12' } } }
    patch "#{url}/settings", params: { config: { contratos: models } }, headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body.dig('config', 'contratos', 'scm')).to eq('modelo' => 'tpl-scm', 'nome' => 'Termo SCM',
                                                                        'fixos' => { '{{versao_contrato_scm}}' => 'SCM-2024.12' })
    expect(AgentToolSetting.for(account).contract_fixed_values('tpl-scm')).to eq('{{versao_contrato_scm}}' => 'SCM-2024.12')

    patch "#{url}/settings", params: { config: { contratos: { outro: { modelo: 'x' } } } }, headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'saves the Google Maps key without ever returning it, and keeps it when the field comes blank' do
    patch "#{url}/settings", params: { google_maps_api_key: 'maps-key' }, headers: admin.create_new_auth_token, as: :json
    patch "#{url}/settings", params: { google_maps_api_key: '' }, headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body['google_maps_key_saved']).to be(true)
    expect(response.body).not_to include('maps-key')
    expect(AgentToolSetting.for(account).google_maps_api_key).to eq('maps-key')
  end

  it 'tests a tool in a simulated session with the phone typed, keeping the session between calls' do
    service = { 'id_cliente_servico' => 1, 'status_prefixo' => 'servico_habilitado', 'phy_addr' => 'SN1' }
    allow(client).to receive(:get).and_return('clientes' => [{ 'id_cliente' => 7, 'cpf_cnpj' => '52998224725', 'servicos' => [service] }])
    allow(client).to receive(:post)

    post "#{url}/run", params: { tool: 'obter_cliente_telefone', phone: '75 99251-1474', reset: true },
                       headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['session']).to include('contracts' => 1, 'selected_contract' => '1')

    post "#{url}/run", params: { tool: 'reiniciar_cpe' }, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body.dig('result', 'message')).to eq(I18n.t('agent_tools.tools.reiniciar_cpe.simulado'))
    expect(client).not_to have_received(:post)

    get "#{url}/runs", headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['payload'].pluck('tool')).to eq(%w[reiniciar_cpe obter_cliente_telefone])
    expect(response.parsed_body['payload'].first['simulated']).to be(true)
  end
end
