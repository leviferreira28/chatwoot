require 'rails_helper'

RSpec.describe 'Evolution Go settings API', type: :request do
  include_context 'with Evolution Go encryption'

  let(:super_admin) { create(:super_admin) }
  let(:url) { '/api/v1/evolution_go_setting' }

  it 'saves the server and uses it instead of the stack variables' do
    with_modified_env(EVOLUTION_GO_URL: 'http://evolution-go:8080', EVOLUTION_GO_API_KEY: 'env-key') do
      patch url, params: { evolution_go_setting: { base_url: 'https://evo.kznet.test', api_key: 'web-key' } },
                 headers: super_admin.create_new_auth_token, as: :json

      expect(response.parsed_body).to include('configured' => true, 'base_url' => 'https://evo.kznet.test', 'api_key_saved' => true)
      expect(response.parsed_body).not_to have_key('api_key')
      expect(EvolutionGoSetting.base_url).to eq('https://evo.kznet.test')
      expect(EvolutionGoSetting.api_key).to eq('web-key')
    end
  end

  it 'keeps the saved key when the form sends it blank' do
    EvolutionGoSetting.create!(base_url: 'https://evo.kznet.test', api_key: 'web-key')

    patch url, params: { evolution_go_setting: { base_url: 'https://evo2.kznet.test', api_key: '' } },
               headers: super_admin.create_new_auth_token, as: :json

    expect(EvolutionGoSetting.first).to have_attributes(base_url: 'https://evo2.kznet.test', api_key: 'web-key')
  end

  it 'reports the stack variables in use when nothing is saved' do
    with_modified_env(EVOLUTION_GO_URL: 'http://evolution-go:8080', EVOLUTION_GO_API_KEY: 'env-key') do
      get url, headers: super_admin.create_new_auth_token, as: :json

      expect(response.parsed_body).to include('configured' => false, 'using_environment' => true, 'environment_url' => 'http://evolution-go:8080')
    end
  end

  it 'tests the server with its key' do
    EvolutionGoSetting.create!(base_url: 'https://evo.kznet.test', api_key: 'web-key')
    stub_request(:get, 'https://evo.kznet.test/instance/all').with(headers: { 'apikey' => 'web-key' })
                                                             .to_return(status: 200, body: { data: [{ id: 'a' }, { id: 'b' }] }.to_json,
                                                                        headers: { 'Content-Type' => 'application/json' })

    post "#{url}/test", headers: super_admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['message']).to include('2')
  end

  it 'is only for super admins' do
    account = create(:account)
    admin = create(:user, account: account, role: :administrator)

    get url, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end
end
