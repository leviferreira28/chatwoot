require 'rails_helper'

RSpec.describe 'SIP extensions API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent, name: 'Ana', display_name: 'Ana') }
  let(:colleague) { create(:user, account: account, role: :agent, name: 'Bruno', display_name: 'Bruno') }

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('sip-credential-test-key-32-bytes')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  it "lists the colleagues' extensions without passwords" do
    AgentSipCredential.create!(account: account, user: agent, sip_username: '605967f5_100_wss', sip_password: 'secret')
    AgentSipCredential.create!(account: account, user: colleague, sip_username: '605967f5_302_wss', sip_password: 'secret')
    other_account = create(:account)
    AgentSipCredential.create!(account: other_account, user: create(:user, account: other_account), sip_username: '999', sip_password: 'x')

    get "/api/v1/accounts/#{account.id}/sip_extensions", headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body['payload']).to eq([{ 'user_id' => colleague.id, 'name' => 'Bruno', 'extension' => '302' }])
  end

  it 'takes the extension out of the PBX login' do
    expect(AgentSipCredential.new(sip_username: '605967f5_100_wss').extension).to eq('100')
    expect(AgentSipCredential.new(sip_username: '2001').extension).to eq('2001')
    expect(AgentSipCredential.new(sip_username: 'ana.souza').extension).to eq('ana.souza')
  end
end
