require 'rails_helper'

RSpec.describe 'Transcription settings API', type: :request do
  include_context 'with WhatsApp QR encryption'

  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/transcription_setting" }

  it 'saves the GroqCloud settings without sending the key back' do
    put url, params: { transcription_setting: { enabled: true, transcribe_outgoing: true, api_key: ' gsk_kznet ',
                                                model: 'whisper-large-v3-turbo', language: 'pt' } },
             headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    setting = account.reload.transcription_setting
    expect(setting.api_key).to eq('gsk_kznet')
    expect(setting.model).to eq('whisper-large-v3-turbo')
    expect(response.parsed_body).to include('configured' => true, 'transcribe_outgoing' => true, 'has_api_key' => true)
    expect(response.parsed_body).not_to have_key('api_key')
  end

  it 'keeps the saved key when the form sends it blank' do
    create(:account_transcription_setting, account: account, api_key: 'gsk_old')

    put url, params: { transcription_setting: { api_key: '', transcribe_incoming: false } },
             headers: admin.create_new_auth_token, as: :json

    expect(account.reload.transcription_setting.api_key).to eq('gsk_old')
    expect(account.transcription_setting.transcribe_incoming).to be(false)
  end

  it 'asks for a new key when the service changes' do
    create(:account_transcription_setting, account: account, api_key: 'gsk_old')

    put url, params: { transcription_setting: { provider: 'openai', model: 'gpt-transcribe' } },
             headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    put url, params: { transcription_setting: { provider: 'openai', model: 'gpt-transcribe', api_key: 'sk_new' } },
             headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:ok)
    expect(account.reload.transcription_setting).to have_attributes(provider: 'openai', api_key: 'sk_new')
  end

  it 'refuses a model of another service' do
    put url, params: { transcription_setting: { provider: 'elevenlabs', model: 'whisper-large-v3', api_key: 'xi' } },
             headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'refuses to turn it on without a key' do
    put url, params: { transcription_setting: { enabled: true } }, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'refuses agents' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it 'removes the service and its key' do
    put url, params: { transcription_setting: { enabled: true, api_key: 'gsk_kznet', model: 'whisper-large-v3-turbo', language: 'pt' } },
             headers: admin.create_new_auth_token, as: :json

    delete url, headers: admin.create_new_auth_token, as: :json

    expect(account.reload.transcription_setting).to be_nil
  end
end
