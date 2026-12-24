require 'rails_helper'

RSpec.describe 'HubSoft settings API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/hubsoft_setting" }
  let(:setting_params) do
    { hubsoft_setting: { base_url: 'https://api.kznet.hubsoft.com.br', client_id: '89', client_secret: 'secret',
                         username: 'api@kznet', password: 'pass' } }
  end

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('hubsoft-setting-test-key-32-byte')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  it 'saves the credentials without returning the secrets' do
    patch url, params: setting_params, headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to include('configured' => true, 'client_id' => '89', 'secrets_saved' => true)
    expect(response.parsed_body.keys).not_to include('client_secret', 'password')
  end

  it 'keeps saved secrets when the form sends them blank' do
    account.create_hubsoft_setting!(setting_params[:hubsoft_setting])

    patch url, params: { hubsoft_setting: { username: 'novo@kznet', client_secret: '', password: '' } },
               headers: admin.create_new_auth_token, as: :json

    expect(account.hubsoft_setting.reload).to have_attributes(username: 'novo@kznet', client_secret: 'secret', password: 'pass')
  end

  it 'reports a refused login on test' do
    account.create_hubsoft_setting!(setting_params[:hubsoft_setting])
    stub_request(:post, 'https://api.kznet.hubsoft.com.br/oauth/token')
      .to_return(status: 401, body: { message: 'The user credentials were incorrect.' }.to_json, headers: { 'Content-Type' => 'application/json' })

    post "#{url}/test", headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['message']).to include('The user credentials were incorrect.')
  end

  it 'is only available to administrators' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it 'removes the connection for administrators only' do
    patch url, params: setting_params, headers: admin.create_new_auth_token, as: :json

    delete url, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)

    delete url, headers: admin.create_new_auth_token, as: :json
    expect(account.reload.hubsoft_setting).to be_nil
  end
end
