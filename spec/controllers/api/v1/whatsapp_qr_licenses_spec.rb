require 'rails_helper'

RSpec.describe 'WhatsApp QR engine license', type: :request do
  include_context 'with WhatsApp QR encryption'

  let(:super_admin) { create(:super_admin) }
  let(:account) { create(:account) }
  let(:url) { '/api/v1/whatsapp_qr_servers/evolution_go' }

  around do |example|
    with_modified_env(EVOLUTION_GO_URL: 'http://evo.test', EVOLUTION_GO_API_KEY: 'server-key') { example.run }
  end

  it 'shows whether the engine is activated' do
    stub_request(:get, 'http://evo.test/license/status').to_return(
      status: 200, body: { status: 'inactive', instance_id: 'abc' }.to_json, headers: { 'Content-Type' => 'application/json' }
    )

    get "#{url}/license", headers: super_admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to eq('status' => 'inactive', 'instance_id' => 'abc')
  end

  it 'reports engines without licensing as not requiring it' do
    stub_request(:get, 'http://evo.test/license/status').to_return(status: 404)

    get "#{url}/license", headers: super_admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to eq('status' => 'not_required')
  end

  it 'starts the registration and finishes it on the callback' do
    redirect_uri = nil
    stub_request(:get, %r{\Ahttp://evo\.test/license/register})
      .with { |request| redirect_uri = request.uri.query_values['redirect_uri'] }
      .to_return(status: 200, body: { status: 'pending', register_url: 'https://license.test/r/1' }.to_json,
                 headers: { 'Content-Type' => 'application/json' })
    activate = stub_request(:get, 'http://evo.test/license/activate?code=xyz')
               .to_return(status: 200, body: { status: 'active' }.to_json, headers: { 'Content-Type' => 'application/json' })

    post "#{url}/license_register", params: { account_id: account.id }, headers: super_admin.create_new_auth_token, as: :json
    expect(response.parsed_body).to eq('register_url' => 'https://license.test/r/1')

    callback = URI(redirect_uri)
    expect(callback.path).to start_with('/webhooks/whatsapp_qr/license/')
    expect(callback.query).to be_nil
    get callback.path, params: { code: 'xyz' }

    expect(activate).to have_been_requested
    expect(response).to redirect_to("/app/accounts/#{account.id}/settings/integration/whatsapp-qr?license=active")
  end

  it 'refuses a callback without a valid state' do
    get '/webhooks/whatsapp_qr/license/forged', params: { code: 'xyz' }

    expect(response).to have_http_status(:bad_request)
  end

  it 'refuses agents' do
    agent = create(:user, account: account, role: :administrator)

    get "#{url}/license", headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end
end
