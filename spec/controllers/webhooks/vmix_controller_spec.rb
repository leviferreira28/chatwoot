require 'rails_helper'

RSpec.describe 'VMix webhooks', type: :request do
  it 'accepts and logs the payload when the token matches' do
    allow(Rails.logger).to receive(:info)

    with_modified_env VOIP_WEBHOOK_TOKEN: 'secret-token' do
      post '/webhooks/vmix/secret-token', params: { event: 'recording' }, as: :json
    end

    expect(response).to have_http_status(:ok)
    expect(Rails.logger).to have_received(:info).with(a_string_including('[VMix webhook]', 'recording'))
  end

  it 'rejects a wrong token' do
    with_modified_env VOIP_WEBHOOK_TOKEN: 'secret-token' do
      post '/webhooks/vmix/wrong-token', params: { event: 'recording' }, as: :json
    end

    expect(response).to have_http_status(:not_found)
  end

  it 'is disabled while no token is configured' do
    with_modified_env VOIP_WEBHOOK_TOKEN: nil do
      post '/webhooks/vmix/anything', as: :json
    end

    expect(response).to have_http_status(:not_found)
  end
end
