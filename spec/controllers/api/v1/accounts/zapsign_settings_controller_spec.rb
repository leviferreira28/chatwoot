require 'rails_helper'

RSpec.describe 'ZapSign settings API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/zapsign_setting" }
  let(:models) { { scm: { modelo: 'tpl-scm', nome: 'Termo SCM', fixos: { '{{versao_contrato_scm}}' => 'SCM-2024.12' } } } }

  it 'is only for administrators' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it 'saves the key in the test environment without returning it, keeps it when blank and hides it from Credenciais' do
    patch url, params: { api_key: 'zs-token-123456', environment: 'sandbox' }, headers: admin.create_new_auth_token, as: :json
    patch url, params: { api_key: '', environment: 'sandbox' }, headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to include('configured' => true, 'environment' => 'sandbox')
    expect(response.body).not_to include('zs-token-123456')
    credential = account.credentials.find_by(provider: 'zapsign')
    expect(credential.api_key).to eq('zs-token-123456')
    expect(credential.endpoint).to eq('https://sandbox.api.zapsign.com.br/api/v1')

    get "/api/v1/accounts/#{account.id}/credentials", headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['payload'].pluck('provider')).not_to include('zapsign')
  end

  it 'saves the contract models with their fixed values and refuses a malformed one or an unknown environment' do
    patch url, params: { models: models }, headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body.dig('models', 'scm', 'fixos')).to eq('{{versao_contrato_scm}}' => 'SCM-2024.12')
    expect(AgentToolSetting.for(account).contract_fixed_values('tpl-scm')).to eq('{{versao_contrato_scm}}' => 'SCM-2024.12')
    expect(Credential.where(provider: 'zapsign')).to be_empty

    patch url, params: { models: { outro: { modelo: 'x' } } }, headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    patch url, params: { api_key: 'zs', environment: 'outro' }, headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'tests the saved key by listing the models' do
    create(:credential, account: account, provider: 'zapsign', name: 'ZapSign', api_key: 'zs-token-123456')
    body = { results: [{ token: 't1', name: 'Termo' }], next: nil }.to_json
    stub_request(:get, 'https://api.zapsign.com.br/api/v1/templates/?page=1')
      .to_return(status: 200, headers: { 'Content-Type' => 'application/json' }, body: body)

    post "#{url}/test", headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body['message']).to include('1')
  end

  it 'turns ZapSign off keeping the key, and removes key and models' do
    patch url, params: { api_key: 'zs-token-123456', models: models }, headers: admin.create_new_auth_token, as: :json
    patch url, params: { enabled: false }, headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to include('configured' => true, 'enabled' => false)
    expect(Zapsign::Client.for(account)).to be_nil
    expect(Zapsign::Client.for(account, even_off: true)).to be_present

    delete url, headers: admin.create_new_auth_token, as: :json
    expect(account.credentials.where(provider: 'zapsign')).to be_empty
    expect(AgentToolSetting.for(account).contract_models).to be_blank
  end
end
