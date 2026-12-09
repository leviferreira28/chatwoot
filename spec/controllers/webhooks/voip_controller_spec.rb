require 'rails_helper'

RSpec.describe 'VoIP webhooks', type: :request do
  let(:voip_setting) do
    create(:account).create_voip_setting!(websocket_url: 'wss://pabx.example.com/ws', sip_domain: 'pabx.example.com')
  end

  it 'accepts and logs the payload for the account of the token' do
    allow(Rails.logger).to receive(:info)

    post "/webhooks/voip?token=#{voip_setting.webhook_token}", params: { event: 'recording' }, as: :json

    expect(response).to have_http_status(:ok)
    expect(Rails.logger).to have_received(:info)
      .with(a_string_including('[VoIP webhook]', "account=#{voip_setting.account_id}", 'recording'))
  end

  it 'rejects an unknown token' do
    post '/webhooks/voip?token=unknown-token', params: { event: 'recording' }, as: :json

    expect(response).to have_http_status(:not_found)
  end
end
