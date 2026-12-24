require 'rails_helper'

RSpec.describe 'VoIP webhooks', type: :request do
  let(:voip_setting) do
    create(:account).create_voip_setting!(websocket_url: 'wss://pabx.example.com/ws', sip_domain: 'pabx.example.com')
  end

  it 'queues the event and logs only its name' do
    allow(Rails.logger).to receive(:info)

    expect do
      post "/webhooks/voip?token=#{voip_setting.webhook_token}", params: { event: 'call.recording', transcription: 'segredo' }, as: :json
    end.to have_enqueued_job(Voip::WebhookEventJob)

    expect(response).to have_http_status(:ok)
    expect(Rails.logger).to have_received(:info).with("[VoIP webhook] account=#{voip_setting.account_id} event=call.recording")
  end

  it 'rejects an unknown token' do
    post '/webhooks/voip?token=unknown-token', params: { event: 'recording' }, as: :json

    expect(response).to have_http_status(:not_found)
  end

  it 'takes and drops events while the account has the phone system off' do
    voip_setting.update!(enabled: false)

    expect do
      post "/webhooks/voip?token=#{voip_setting.webhook_token}", params: { event: 'call.recording' }, as: :json
    end.not_to have_enqueued_job(Voip::WebhookEventJob)
    expect(response).to have_http_status(:ok)
  end
end
