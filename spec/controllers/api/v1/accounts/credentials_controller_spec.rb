require 'rails_helper'

RSpec.describe 'Credentials API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:base) { "/api/v1/accounts/#{account.id}/credentials" }

  it 'is only for administrators' do
    get base, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it "lists the account's own and the global ones shared with it, never the key itself" do
    own = create(:credential, account: account, name: 'Groq', provider: 'groq', api_key: 'gsk_abcdefghijklmnop')
    shared = create(:credential, name: 'OpenAI da KzNet')
    shared.shared_accounts << account
    create(:credential, name: 'De outra conta')
    create(:credential, account: create(:account), name: 'Alheia')

    get base, headers: admin.create_new_auth_token, as: :json

    payload = response.parsed_body['payload']
    expect(payload.pluck('name')).to eq(['Groq', 'OpenAI da KzNet'])
    expect(payload.first).to include('masked_key' => 'gsk_…mnop', 'global' => false)
    expect(payload.last['global']).to be(true)
    expect(response.body).not_to include('gsk_abcdefghijklmnop')
    expect(own.reload.api_key).to eq('gsk_abcdefghijklmnop')
  end

  it 'creates one, keeps the key when it comes blank on edit, and refuses editing a global one' do
    post base, params: { credential: { name: 'Claude', provider: 'anthropic', api_key: 'sk-ant-123456789012' } },
               headers: admin.create_new_auth_token, as: :json
    credential = account.credentials.last

    put "#{base}/#{credential.id}", params: { credential: { name: 'Claude KzNet', api_key: '' } },
                                    headers: admin.create_new_auth_token, as: :json

    expect(credential.reload.name).to eq('Claude KzNet')
    expect(credential.api_key).to eq('sk-ant-123456789012')

    global = create(:credential)
    global.shared_accounts << account
    put "#{base}/#{global.id}", params: { credential: { name: 'Minha' } }, headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:not_found)
  end

  it 'asks for the address of an OpenAI-compatible service' do
    post base, params: { credential: { name: 'DeepSeek', provider: 'openai_compatible', api_key: 'sk-123456789012' } },
               headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it "tests the key with one small call and gives the service's reason when it fails" do
    credential = create(:credential, account: account, provider: 'groq')
    stub_request(:get, 'https://api.groq.com/openai/v1/models')
      .to_return(status: 401, body: { error: { message: 'Invalid API Key' } }.to_json, headers: { 'Content-Type' => 'application/json' })

    post "#{base}/#{credential.id}/test", headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to eq('ok' => false, 'error' => '401: Invalid API Key')
  end

  it "lists the service's models with their kind, for a key being typed and for a saved credential" do
    models = { data: [{ id: 'gpt-5.1' }, { id: 'text-embedding-3-small' }, { id: 'gpt-4.1-mini' }, { id: 'whisper-1' }] }
    stub_request(:get, 'https://api.openai.com/v1/models')
      .with(headers: { 'Authorization' => 'Bearer sk-typed-123456' })
      .to_return(status: 200, body: models.to_json, headers: { 'Content-Type' => 'application/json' })

    post "#{base}/preview_models", params: { credential: { provider: 'openai', api_key: 'sk-typed-123456' } },
                                   headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['payload']).to eq([
                                                    { 'id' => 'gpt-4.1-mini', 'kind' => 'text' },
                                                    { 'id' => 'gpt-5.1', 'kind' => 'text' },
                                                    { 'id' => 'text-embedding-3-small', 'kind' => 'embedding' },
                                                    { 'id' => 'whisper-1', 'kind' => 'transcription' }
                                                  ])

    saved = create(:credential, account: account, api_key: 'sk-typed-123456')
    get "#{base}/#{saved.id}/models", headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['payload'].pluck('id')).to include('whisper-1', 'gpt-5.1')
  end

  it "lists Gemini models through Google's OpenAI-compatible API, without the models/ prefix" do
    models = { data: [{ id: 'models/gemini-2.5-flash' }, { id: 'models/text-embedding-004' }, { id: 'models/imagen-4.0-generate-001' }] }
    stub_request(:get, 'https://generativelanguage.googleapis.com/v1beta/openai/models')
      .with(headers: { 'Authorization' => 'Bearer AIza-typed-123456' })
      .to_return(status: 200, body: models.to_json, headers: { 'Content-Type' => 'application/json' })

    post "#{base}/preview_models", params: { credential: { provider: 'gemini', api_key: 'AIza-typed-123456' } },
                                   headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['payload']).to eq([
                                                    { 'id' => 'gemini-2.5-flash', 'kind' => 'text' },
                                                    { 'id' => 'imagen-4.0-generate-001', 'kind' => 'image' },
                                                    { 'id' => 'text-embedding-004', 'kind' => 'embedding' }
                                                  ])
  end

  describe 'AI features' do
    let(:features) { "/api/v1/accounts/#{account.id}/ai_feature_settings" }

    it 'links a feature to a credential and model, and refuses one the account may not use' do
      own = create(:credential, account: account, provider: 'groq')

      put "#{features}/template_writer", params: { ai_feature_setting: { credential_id: own.id, model: 'llama-3.3-70b-versatile' } },
                                         headers: admin.create_new_auth_token, as: :json
      expect(account.ai_feature_settings.find_by(feature: 'template_writer').model_to_use).to eq('llama-3.3-70b-versatile')

      foreign = create(:credential)
      put "#{features}/copilot", params: { ai_feature_setting: { credential_id: foreign.id } },
                                 headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)

      get features, headers: admin.create_new_auth_token, as: :json
      linked = { 'feature' => 'template_writer', 'credential_id' => own.id, 'model' => 'llama-3.3-70b-versatile' }
      expect(response.parsed_body['payload']).to include(hash_including(linked))
    end

    it 'analyses media only through Gemini, with the kinds chosen' do
      openai = create(:credential, account: account, provider: 'openai')
      put "#{features}/media_analysis", params: { ai_feature_setting: { credential_id: openai.id } }, headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)

      gemini = create(:credential, account: account, provider: 'gemini')
      put "#{features}/media_analysis", params: { ai_feature_setting: { credential_id: gemini.id, media_types: %w[image pdf] } },
                                        headers: admin.create_new_auth_token, as: :json
      expect(response.parsed_body['media_types']).to eq(%w[image pdf])
    end

    it 'keeps a reserve credential, refuses a reserve outside Gemini for media and removes it when emptied' do
      gemini = create(:credential, account: account, provider: 'gemini')
      reserve = create(:credential, account: account, provider: 'gemini')
      openai = create(:credential, account: account, provider: 'openai')
      url = "#{features}/media_analysis"

      put url, params: { ai_feature_setting: { credential_id: gemini.id, fallback_credential_id: openai.id } },
               headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)

      put url, params: { ai_feature_setting: { credential_id: gemini.id, fallback_credential_id: reserve.id, fallback_model: 'gemini-lite' } },
               headers: admin.create_new_auth_token, as: :json
      expect(response.parsed_body.slice('fallback_credential_id', 'fallback_model')).to eq('fallback_credential_id' => reserve.id,
                                                                                             'fallback_model' => 'gemini-lite')

      put url, params: { ai_feature_setting: { credential_id: gemini.id, fallback_credential_id: '' } },
               headers: admin.create_new_auth_token, as: :json
      expect(account.ai_feature_settings.find_by(feature: 'media_analysis').attempts.size).to eq(1)
    end
  end
end
