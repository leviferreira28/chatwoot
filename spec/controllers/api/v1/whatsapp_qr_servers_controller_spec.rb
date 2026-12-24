require 'rails_helper'

RSpec.describe 'WhatsApp QR servers API', type: :request do
  include_context 'with WhatsApp QR encryption'

  let(:super_admin) { create(:super_admin) }
  let(:url) { '/api/v1/whatsapp_qr_servers' }

  it 'lists both engines, with the stack server in use when nothing is saved' do
    with_modified_env(EVOLUTION_GO_URL: 'http://evolution-go:8080', EVOLUTION_GO_API_KEY: 'env-key') do
      get url, headers: super_admin.create_new_auth_token, as: :json

      go, api = response.parsed_body['payload']
      expect(go).to include('provider' => 'evolution_go', 'configured' => false, 'environment_url' => 'http://evolution-go:8080')
      expect(api).to include('provider' => 'evolution_api', 'configured' => false, 'environment_url' => nil)
    end
  end

  it 'saves a server and uses it instead of the variables, keeping the key when sent blank' do
    with_modified_env(EVOLUTION_API_URL: 'http://evolution-api:8080', EVOLUTION_API_KEY: 'env-key') do
      patch "#{url}/evolution_api", params: { whatsapp_qr_server: { base_url: 'https://evo.kznet.test', api_key: 'web-key' } },
                                    headers: super_admin.create_new_auth_token, as: :json
      expect(response.parsed_body).to include('configured' => true, 'api_key_saved' => true)
      expect(response.parsed_body).not_to have_key('api_key')

      patch "#{url}/evolution_api", params: { whatsapp_qr_server: { base_url: 'https://evo2.kznet.test', api_key: '' } },
                                    headers: super_admin.create_new_auth_token, as: :json

      expect(WhatsappQrServer.base_url('evolution_api')).to eq('https://evo2.kznet.test')
      expect(WhatsappQrServer.api_key('evolution_api')).to eq('web-key')
    end
  end

  it 'tests the server with its key' do
    WhatsappQrServer.create!(provider: 'evolution_go', base_url: 'https://evo.kznet.test', api_key: 'web-key')
    stub_request(:get, 'https://evo.kznet.test/instance/all').with(headers: { 'apikey' => 'web-key' })
                                                             .to_return(status: 200, body: { data: [{ id: 'a' }, { id: 'b' }] }.to_json,
                                                                        headers: { 'Content-Type' => 'application/json' })

    post "#{url}/evolution_go/test", headers: super_admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['message']).to include('2')
  end

  it 'is only for super admins' do
    admin = create(:user, account: create(:account), role: :administrator)

    get url, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it 'removes a saved server, going back to the variables' do
    WhatsappQrServer.create!(provider: 'evolution_go', base_url: 'https://go.example.com', api_key: 'saved-key')

    delete "#{url}/evolution_go", headers: super_admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to include('provider' => 'evolution_go', 'configured' => false)
    expect(WhatsappQrServer.exists?(provider: 'evolution_go')).to be(false)
  end
end
