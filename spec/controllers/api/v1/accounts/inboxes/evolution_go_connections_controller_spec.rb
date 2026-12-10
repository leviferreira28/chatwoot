require 'rails_helper'

RSpec.describe 'Evolution Go connections API', type: :request do
  include_context 'with Evolution Go encryption'

  let(:connection) { create(:evolution_go_connection, status: 'disconnected') }
  let(:account) { connection.account }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/inboxes/#{connection.inbox_id}/evolution_go_connection" }
  let(:json) { { 'Content-Type' => 'application/json' } }

  around do |example|
    with_modified_env(EVOLUTION_GO_URL: 'http://evo.test', EVOLUTION_GO_API_KEY: 'server-key', FRONTEND_URL: 'https://chat.test') { example.run }
  end

  it 'connects the session with the inbox webhook and returns the QR code to read' do
    connect = stub_request(:post, 'http://evo.test/instance/connect')
              .with(body: { webhookUrl: "https://chat.test/webhooks/evolution_go?token=#{connection.webhook_token}",
                            subscribe: %w[MESSAGE CONNECTION], immediate: true }.to_json,
                    headers: { 'apikey' => connection.instance_token })
              .to_return(status: 200, body: { message: 'success' }.to_json, headers: json)
    stub_request(:get, 'http://evo.test/instance/status')
      .to_return(status: 200, body: { data: { Connected: true, LoggedIn: false } }.to_json, headers: json)
    stub_request(:get, 'http://evo.test/instance/qr')
      .to_return(status: 200, body: { data: { qrcode: 'data:image/png;base64,QR', code: '2@x' } }.to_json, headers: json)

    post "#{url}/connect", headers: admin.create_new_auth_token, as: :json

    expect(connect).to have_been_requested
    expect(response.parsed_body).to include('status' => 'connecting', 'qr_code' => 'data:image/png;base64,QR', 'hybrid_transport' => false)
  end

  it 'reports the session connected once the phone has read the code' do
    connection.update!(status: 'connecting')
    stub_request(:get, 'http://evo.test/instance/status')
      .to_return(status: 200, body: { data: { Connected: true, LoggedIn: true } }.to_json, headers: json)

    get url, headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to include('status' => 'connected', 'qr_code' => nil)
    expect(connection.reload.connected_at).to be_present
  end

  it 'shows the server error when Evolution Go is down' do
    stub_request(:get, 'http://evo.test/instance/status').to_return(status: 500, body: { error: 'boom' }.to_json, headers: json)

    get url, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['message']).to eq('boom')
  end

  it 'is only for administrators' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it 'creates the inbox with its Evolution Go instance' do
    create_instance = stub_request(:post, 'http://evo.test/instance/create')
                      .with(headers: { 'apikey' => 'server-key' })
                      .to_return(status: 200, body: { message: 'success', data: { id: 'evo-uuid' } }.to_json, headers: json)

    post "/api/v1/accounts/#{account.id}/evolution_go_inboxes", params: { name: 'WhatsApp QR' }, headers: admin.create_new_auth_token, as: :json

    expect(create_instance).to have_been_requested
    inbox = account.inboxes.find(response.parsed_body['id'])
    expect(inbox).to have_attributes(name: 'WhatsApp QR', channel_type: 'Channel::Api')
    expect(inbox.evolution_go_connection.instance_id).to eq('evo-uuid')
  end
end
