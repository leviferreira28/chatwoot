require 'rails_helper'

RSpec.describe 'Agents API: softphone extension', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/agents" }

  # The extension password is always encrypted, and the test environment has no encryption keys
  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('sip-credential-test-key-32-bytes')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  def credential_of(user)
    AgentSipCredential.find_by(account: account, user: user)
  end

  it 'creates the agent with the extension typed by the administrator' do
    post url, params: { name: 'Ana', email: 'ana@kznet.com.br', role: 'agent', sip_username: ' 101 ', sip_password: 'segredo' },
              headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:success)
    created = account.users.find_by!(email: 'ana@kznet.com.br')
    expect(credential_of(created)).to have_attributes(sip_username: '101', sip_password: 'segredo')
    expect(response.parsed_body['sip_username']).to eq('101')
    expect(response.parsed_body).not_to have_key('sip_password')
  end

  it 'refuses an extension without its password before creating the agent' do
    headers = admin.create_new_auth_token

    expect do
      post url, params: { name: 'Bia', email: 'bia@kznet.com.br', role: 'agent', sip_username: '102' }, headers: headers, as: :json
    end.not_to change(User, :count)

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'changes the extension keeping the saved password, and removes it when the user is cleared' do
    create(:agent_sip_credential, account: account, user: agent, sip_username: '103', sip_password: 'antiga')

    put "#{url}/#{agent.id}", params: { sip_username: '104', sip_password: '' }, headers: admin.create_new_auth_token, as: :json
    expect(credential_of(agent)).to have_attributes(sip_username: '104', sip_password: 'antiga')

    put "#{url}/#{agent.id}", params: { sip_username: '' }, headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:success)
    expect(credential_of(agent)).to be_nil
  end

  it 'shows the extension logins only to administrators' do
    create(:agent_sip_credential, account: account, user: agent, sip_username: '105')

    get url, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body.find { |item| item['id'] == agent.id }['sip_username']).to eq('105')

    get url, headers: agent.create_new_auth_token, as: :json
    expect(response.parsed_body.find { |item| item['id'] == agent.id }).not_to have_key('sip_username')
  end
end
