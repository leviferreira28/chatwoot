require 'rails_helper'

RSpec.describe 'SIP Credentials API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/sip_credential" }

  # sip_password is always encrypted, and the test environment has no ACTIVE_RECORD_ENCRYPTION_* keys
  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('sip-credential-test-key-32-bytes')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  it 'saves and returns the softphone login of the current agent only' do
    with_modified_env VOIP_WEBSOCKET_URL: 'wss://pbx.example.com/ws', VOIP_SIP_DOMAIN: 'pbx.example.com' do
      put url, params: { sip_credential: { sip_username: '605967f5_100_wss', sip_password: 'secret' } },
               headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body).to include(
        'configured' => true, 'sip_username' => '605967f5_100_wss', 'websocket_url' => 'wss://pbx.example.com/ws'
      )

      other_agent = create(:user, account: account, role: :agent)
      get url, headers: other_agent.create_new_auth_token, as: :json

      expect(response.parsed_body).to include('configured' => false, 'sip_password' => nil)
    end
  end

  it 'stores the password encrypted' do
    put url, params: { sip_credential: { sip_username: 'user_wss', sip_password: 'secret' } },
             headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:success)
    credential = AgentSipCredential.find_by!(account: account, user: agent)
    raw_password = credential.read_attribute_before_type_cast(:sip_password)
    expect(raw_password).to be_present
    expect(raw_password).not_to include('secret')
    expect(credential.sip_password).to eq('secret')
  end

  it 'keeps the saved password when the form sends it blank' do
    create(:agent_sip_credential, account: account, user: agent, sip_username: 'old_wss', sip_password: 'secret')

    put url, params: { sip_credential: { sip_username: 'new_wss', sip_password: '' } }, headers: agent.create_new_auth_token, as: :json

    credential = AgentSipCredential.find_by(account: account, user: agent)
    expect(credential.sip_username).to eq('new_wss')
    expect(credential.sip_password).to eq('secret')
  end

  it 'gives the softphone nothing to register to while the account has the phone system off' do
    account.create_voip_setting!(websocket_url: 'wss://pabx.example.com/ws', sip_domain: 'pabx.example.com', enabled: false)

    get url, headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body).to include('phone_off' => true, 'websocket_url' => nil, 'sip_domain' => nil)
  end
end
