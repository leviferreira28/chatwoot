require 'rails_helper'

RSpec.describe 'Copilot settings API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/copilot_setting" }

  # Saving an enabled OpenAI integration checks the key against the models route
  before { stub_request(:get, 'https://api.openai.com/v1/models').to_return(status: 200) }

  it 'saves the key in the OpenAI integration and turns on automatic suggestions' do
    put url, params: { copilot_setting: { api_key: 'sk-kznet', auto_suggestions: true, custom_prompt: 'Assine como Katia' } },
             headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    hook = account.hooks.find_by(app_id: 'openai')
    expect(hook.settings).to eq('api_key' => 'sk-kznet', 'auto_suggestions' => true, 'custom_prompt' => 'Assine como Katia')
    expect(response.parsed_body).to include('configured' => true, 'auto_suggestions' => true, 'has_api_key' => true)
    expect(response.parsed_body).not_to have_key('api_key')
  end

  it 'keeps the saved key when the form sends it blank' do
    create(:integrations_hook, account: account, app_id: 'openai', settings: { 'api_key' => 'sk-old' })

    put url, params: { copilot_setting: { api_key: '', auto_suggestions: false } }, headers: admin.create_new_auth_token, as: :json

    expect(account.hooks.find_by(app_id: 'openai').settings['api_key']).to eq('sk-old')
  end

  it 'refuses to save without a key' do
    put url, params: { copilot_setting: { auto_suggestions: true } }, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'lets agents see only whether the copilot is ready' do
    create(:integrations_hook, account: account, app_id: 'openai',
                               settings: { 'api_key' => 'sk-old', 'auto_suggestions' => true, 'custom_prompt' => 'segredo' })

    get url, headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body).to eq('configured' => true, 'enabled' => true, 'auto_suggestions' => true)
  end

  it 'does not let agents change it' do
    put url, params: { copilot_setting: { api_key: 'sk-agent' } }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end
end
