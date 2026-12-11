require 'rails_helper'

RSpec.describe 'WhatsApp QR connections API', type: :request do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, status: 'disconnected') }
  let(:account) { connection.account }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/inboxes/#{connection.inbox_id}/whatsapp_qr_connection" }
  let(:json) { { 'Content-Type' => 'application/json' } }

  around do |example|
    with_modified_env(EVOLUTION_GO_URL: 'http://evo.test', EVOLUTION_GO_API_KEY: 'server-key',
                      EVOLUTION_API_URL: 'http://evo-api.test', EVOLUTION_API_KEY: 'api-key', FRONTEND_URL: 'https://chat.test') do
      example.run
    end
  end

  it 'connects the session with the inbox webhook and returns the QR code to read' do
    connect = stub_request(:post, 'http://evo.test/instance/connect')
              .with(body: { webhookUrl: "https://chat.test/webhooks/whatsapp_qr?token=#{connection.webhook_token}",
                            subscribe: %w[MESSAGE CONNECTION], immediate: true }.to_json,
                    headers: { 'apikey' => connection.instance_token })
              .to_return(status: 200, body: { message: 'success' }.to_json, headers: json)
    stub_request(:get, 'http://evo.test/instance/status')
      .to_return(status: 200, body: { data: { Connected: true, LoggedIn: false } }.to_json, headers: json)
    stub_request(:get, 'http://evo.test/instance/qr')
      .to_return(status: 200, body: { data: { qrcode: 'data:image/png;base64,QR' } }.to_json, headers: json)

    post "#{url}/connect", headers: admin.create_new_auth_token, as: :json

    expect(connect).to have_been_requested
    expect(response.parsed_body).to include('status' => 'connecting', 'qr_code' => 'data:image/png;base64,QR',
                                            'provider' => 'evolution_go', 'hybrid_transport' => false)
  end

  it 'reports the session connected once the phone has read the code' do
    connection.update!(status: 'connecting')
    stub_request(:get, 'http://evo.test/instance/status')
      .to_return(status: 200, body: { data: { Connected: true, LoggedIn: true } }.to_json, headers: json)

    get url, headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to include('status' => 'connected', 'qr_code' => nil)
    expect(connection.reload.connected_at).to be_present
  end

  it 'shows the server error when the engine is down' do
    stub_request(:get, 'http://evo.test/instance/status').to_return(status: 500, body: { error: 'boom' }.to_json, headers: json)

    get url, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['message']).to eq('boom')
  end

  it 'gives the code to link a Zapo number without the QR code' do
    connection.update!(provider: 'zapo')
    base = "http://zapo.test/instances/#{connection.instance_id}"
    stub_request(:post, "#{base}/connect").to_return(status: 200, body: { ok: true }.to_json, headers: json)
    stub_request(:get, "#{base}/state").to_return(status: 200, body: { status: 'qr', qr: nil }.to_json, headers: json)
    stub_request(:post, "#{base}/pairing-code").with(body: { phone: '5575999990000' }.to_json)
                                              .to_return(status: 200, body: { code: 'ABCD1234' }.to_json, headers: json)

    with_modified_env(ZAPO_URL: 'http://zapo.test', ZAPO_API_KEY: 'zapo-key') do
      post "#{url}/pairing_code", params: { phone: '+55 (75) 99999-0000' }, headers: admin.create_new_auth_token, as: :json
    end

    expect(response.parsed_body).to eq('code' => 'ABCD1234')
  end

  it 'is only for administrators' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it 'creates an inbox on the chosen engine' do
    create_instance = stub_request(:post, 'http://evo-api.test/instance/create')
                      .with(headers: { 'apikey' => 'api-key' })
                      .to_return(status: 201, body: { instance: { instanceId: 'api-uuid' } }.to_json, headers: json)

    post "/api/v1/accounts/#{account.id}/whatsapp_qr_inboxes", params: { name: 'WhatsApp QR', provider: 'evolution_api' },
                                                               headers: admin.create_new_auth_token, as: :json

    expect(create_instance).to have_been_requested
    inbox = account.inboxes.find(response.parsed_body['id'])
    expect(inbox).to have_attributes(name: 'WhatsApp QR', channel_type: 'Channel::Api')
    expect(inbox.whatsapp_qr_connection).to have_attributes(provider: 'evolution_api', instance_id: 'api-uuid')
  end
end
