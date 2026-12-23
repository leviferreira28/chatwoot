require 'rails_helper'

RSpec.describe 'ZapSign webhook', type: :request do
  let(:account) { create(:account) }
  let(:url) { "/webhooks/zapsign/#{account.id}" }

  it 'takes the events that bring the account secret' do
    headers = { 'Authorization' => "Bearer #{Zapsign::Webhook.secret(account)}" }

    expect { post url, params: { event_type: 'doc_signed', token: 'doc-1', status: 'signed' }, headers: headers, as: :json }
      .to have_enqueued_job(Zapsign::WebhookJob).with(account.id, hash_including('token' => 'doc-1'))
    expect(response).to have_http_status(:ok)
  end

  it 'refuses the others' do
    post url, params: { event_type: 'doc_signed', token: 'doc-1' }, headers: { 'Authorization' => 'Bearer wrong' }, as: :json

    expect(response).to have_http_status(:unauthorized)
  end
end
