require 'rails_helper'

RSpec.describe 'HubSoft network API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }
  let(:base) { 'https://api.kznet.hubsoft.com.br' }
  let(:url) { "/api/v1/accounts/#{account.id}/hubsoft_network" }
  let(:json) { { 'Content-Type' => 'application/json' } }

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('hubsoft-setting-test-key-32-byte')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  before do
    create(:inbox_member, inbox: inbox, user: agent)
    account.create_hubsoft_setting!(base_url: base, client_id: '89', client_secret: 'secret', username: 'api@kznet', password: 'pass')
    stub_request(:post, "#{base}/oauth/token").to_return(status: 200, body: { access_token: 'tok', expires_in: 2_592_000 }.to_json, headers: json)
  end

  it 'drops the connection and records it in the conversation' do
    stub_request(:get, "#{base}/api/v1/integracao/cliente/solicitar_desconexao/11000")
      .to_return(status: 200, body: { status: 'success', msg: 'A desconexão foi bem sucedida para o login maria!' }.to_json, headers: json)

    post "#{url}/run", params: { conversation_id: conversation.display_id, service_id: 11_000, network_action: 'disconnect' },
                       headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body['message']).to eq('A desconexão foi bem sucedida para o login maria!')
    expect(conversation.messages.activity.last.content).to include('11000', 'A desconexão foi bem sucedida para o login maria!')
  end

  it 'clears the MAC bound to the authentication, and refuses unknown actions' do
    reset = stub_request(:post, "#{base}/api/v1/integracao/cliente/reset_mac_addr")
            .with(body: { id_cliente_servico: '11000' }.to_json)
            .to_return(status: 200, body: { status: 'success', msg: 'Endereço MAC resetado com sucesso!' }.to_json, headers: json)

    post "#{url}/run", params: { conversation_id: conversation.display_id, service_id: 11_000, network_action: 'reset_mac' },
                       headers: agent.create_new_auth_token, as: :json
    expect(reset).to have_been_requested

    post "#{url}/run", params: { conversation_id: conversation.display_id, service_id: 11_000, network_action: 'suspend' },
                       headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'shows the PPPoE login and password, audited and never cached, unless the administrator hid it' do
    customer = { servicos: [{ id_cliente_servico: 11_000, login: 'maria', senha: 's3nh4' }] }
    stub_request(:get, "#{base}/api/v1/integracao/cliente")
      .with(query: hash_including(busca: 'id_cliente_servico', termo_busca: '11000'))
      .to_return(status: 200, body: { status: 'success', clientes: [customer] }.to_json, headers: json)

    post "#{url}/pppoe", params: { conversation_id: conversation.display_id, service_id: 11_000 }, headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body).to eq('login' => 'maria', 'password' => 's3nh4')
    expect(response.headers['Cache-Control']).to include('no-store')
    expect(AuditEntry.where(account_id: account.id, action: 'pppoe_viewed').count).to eq(1)

    account.hubsoft_setting.update!(show_pppoe_password: 'false')
    post "#{url}/pppoe", params: { conversation_id: conversation.display_id, service_id: 11_000 }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
  end
end
