require 'rails_helper'

RSpec.describe 'SIP Credentials API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/sip_credential" }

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

    raw_password = AgentSipCredential.connection.select_value(AgentSipCredential.select(:sip_password).to_sql)
    expect(raw_password).not_to eq('secret')
  end

  it 'keeps the saved password when the form sends it blank' do
    create(:agent_sip_credential, account: account, user: agent, sip_username: 'old_wss', sip_password: 'secret')

    put url, params: { sip_credential: { sip_username: 'new_wss', sip_password: '' } }, headers: agent.create_new_auth_token, as: :json

    credential = AgentSipCredential.find_by(account: account, user: agent)
    expect(credential.sip_username).to eq('new_wss')
    expect(credential.sip_password).to eq('secret')
  end
end
