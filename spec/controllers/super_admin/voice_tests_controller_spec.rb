require 'rails_helper'

RSpec.describe 'Super Admin voice test', type: :request do
  let(:super_admin) { create(:super_admin) }
  let(:url) { '/super_admin/voice_test' }

  before do
    create(:installation_config, name: 'ELEVENLABS_API_KEY', value: 'eleven-key')
    create(:installation_config, name: 'ELEVENLABS_VOICE_ID', value: 'voz123')
  end

  # GlobalConfig keeps the values in Redis, which outlives the example's database rollback
  after { GlobalConfig.clear_cache }

  it 'redirects a visitor who is not a super admin' do
    post url

    expect(response).to have_http_status(:redirect)
    expect(response.location).not_to include('config=elevenlabs')
  end

  it 'plays the test phrase in the saved voice, asking ElevenLabs even when it was cached' do
    allow(Rails.cache).to receive(:fetch).and_return('CACHED')
    speech = stub_request(:post, %r{api.elevenlabs.io/v1/text-to-speech/voz123})
             .with(headers: { 'xi-api-key' => 'eleven-key' })
             .to_return(status: 200, body: 'MP3DATA', headers: { 'Content-Type' => 'audio/mpeg' })
    sign_in(super_admin, scope: :super_admin)

    post url

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq('text/html')
    expect(response.body).to include("data:audio/mpeg;base64,#{Base64.strict_encode64('MP3DATA')}")
    expect(speech).to have_been_requested
  end

  it "shows ElevenLabs' own reason when it refuses" do
    stub_request(:post, %r{api.elevenlabs.io/v1/text-to-speech/voz123})
      .to_return(status: 401, body: { detail: { status: 'invalid_api_key', message: 'Invalid API key' } }.to_json)
    sign_in(super_admin, scope: :super_admin)

    post url

    expect(response).to redirect_to('/super_admin/app_config?config=elevenlabs')
    expect(flash[:alert]).to include('401: Invalid API key')
  end
end
