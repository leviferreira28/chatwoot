require 'rails_helper'

RSpec.describe 'Account VoIP settings API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/voip_setting" }
  let(:pbx_params) do
    { voip_setting: { provider_name: 'Issabel', websocket_url: 'wss://pabx.example.com:8089/ws',
                      sip_domain: 'pabx.example.com', dial_strip_prefix: '55' } }
  end

  it 'saves the PBX of the account and gives it a webhook address' do
    patch url, params: pbx_params, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to include('configured' => true, 'sip_domain' => 'pabx.example.com')
    expect(response.parsed_body['webhook_url']).to end_with("/webhooks/voip?token=#{account.voip_setting.webhook_token}")
  end

  it 'gives the agents softphone the account PBX instead of the installation default' do
    account.create_voip_setting!(pbx_params[:voip_setting])
    # sip_password is always encrypted, and the test environment has no ACTIVE_RECORD_ENCRYPTION_* keys
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('sip-credential-test-key-32-bytes')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) do
      AgentSipCredential.create!(account: account, user: agent, sip_username: '1001_wss', sip_password: 'secret')

      with_modified_env VOIP_WEBSOCKET_URL: 'wss://default.example.com/ws', VOIP_SIP_DOMAIN: 'default.example.com' do
        get "/api/v1/accounts/#{account.id}/sip_credential", headers: agent.create_new_auth_token, as: :json
      end
    end

    expect(response.parsed_body).to include('websocket_url' => 'wss://pabx.example.com:8089/ws', 'sip_domain' => 'pabx.example.com')
  end

  it 'turns on the route to the customers WhatsApp' do
    patch url, params: { voip_setting: pbx_params[:voip_setting].merge(whatsapp_route_enabled: true) },
               headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to include('whatsapp_route_enabled' => true)
  end

  it 'rejects an address that is not wss' do
    patch url, params: { voip_setting: pbx_params[:voip_setting].merge(websocket_url: 'http://pabx.example.com') },
               headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'replaces the webhook token' do
    setting = account.create_voip_setting!(pbx_params[:voip_setting])
    old_token = setting.webhook_token

    post "#{url}/regenerate_webhook_token", headers: admin.create_new_auth_token, as: :json

    expect(setting.reload.webhook_token).not_to eq(old_token)
  end

  it 'is only available to administrators' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it 'turns the phone system off without erasing it and lets only administrators remove it' do
    patch url, params: pbx_params, headers: admin.create_new_auth_token, as: :json
    patch url, params: { voip_setting: { enabled: false } }, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body).to include('enabled' => false, 'sip_domain' => 'pabx.example.com')

    delete url, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)

    delete url, headers: admin.create_new_auth_token, as: :json
    expect(account.reload.voip_setting).to be_nil
  end
end
