require 'rails_helper'

RSpec.describe 'Voice API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/voice" }

  # GlobalConfig keeps the ElevenLabs values in Redis, so no voice from another spec leaks in
  before { GlobalConfig.clear_cache }
  after { GlobalConfig.clear_cache }

  it 'answers 404 without an ElevenLabs voice, so the browser voice is used' do
    post url, params: { text: 'Olá' }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:not_found)
  end

  it 'speaks the text in the configured ElevenLabs voice' do
    create(:installation_config, name: 'ELEVENLABS_API_KEY', value: 'eleven-key')
    create(:installation_config, name: 'ELEVENLABS_VOICE_ID', value: 'voz123')
    speech = stub_request(:post, %r{api.elevenlabs.io/v1/text-to-speech/voz123})
             .with(headers: { 'xi-api-key' => 'eleven-key' }, body: hash_including('text' => 'Olá', 'model_id' => 'eleven_multilingual_v2'))
             .to_return(status: 200, body: 'MP3DATA', headers: { 'Content-Type' => 'audio/mpeg' })

    post url, params: { text: 'Olá' }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq('audio/mpeg')
    expect(response.body).to eq('MP3DATA')
    expect(speech).to have_been_requested
  end
end
