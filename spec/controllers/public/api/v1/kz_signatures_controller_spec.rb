require 'rails_helper'

RSpec.describe 'Public KzChat signature API', type: :request do
  let(:account) { create(:account) }
  let(:contact) { create(:contact, account: account, name: 'Maria Silva', phone_number: '+5575999990000') }
  let(:conversation) { create(:conversation, account: account, contact: contact) }
  let(:contract) { kz_signature_request(conversation) }
  let(:url) { '/public/api/v1/kz_signature' }
  let(:headers) { { 'X-Signature-Token' => contract.token } }
  let(:png) { "data:image/png;base64,#{Base64.strict_encode64(File.binread('spec/assets/avatar.png'))}" }

  it 'shows the contract and its PDF to whoever has the link token, noting the first visit' do
    get url, headers: headers, as: :json

    expect(response.parsed_body).to include('name' => 'Termo SCM', 'status' => 'pending', 'otp_required' => true, 'phone_end' => '0000')
    expect(contract.reload.events.pluck('event')).to eq(['opened'])

    get "#{url}/document", headers: headers
    expect(response.body).to eq('%PDF-1.4 original')

    get url, headers: { 'X-Signature-Token' => 'wrong-token' }, as: :json
    expect(response).to have_http_status(:not_found)
  end

  it 'signs only after the code, with the consent and a drawing, then seals it in the background' do
    post "#{url}/sign", params: { accepted: true, signature: png }, headers: headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    contract.update!(otp_verified_at: Time.current)
    post "#{url}/sign", params: { accepted: false, signature: png }, headers: headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    expect do
      post "#{url}/sign", params: { accepted: true, signature: png }, headers: headers, as: :json
    end.to have_enqueued_job(KzSignature::FinalizeJob)
    expect(contract.reload).to have_attributes(status: 'signing', signed_at: be_present)
    expect(contract.signature_image).to be_attached
    expect(contract.events.pluck('event')).to eq(%w[consent signed])
  end

  it 'takes a typed name instead of a drawing when the model has no code' do
    contract.update!(options: { 'otp' => false })

    post "#{url}/sign", params: { accepted: true, typed_name: 'Maria Silva' }, headers: headers, as: :json

    expect(response.parsed_body['status']).to eq('signing')
    expect(contract.reload.events.last).to include('event' => 'signed', 'typed_name' => 'Maria Silva')
  end

  it 'lets the customer refuse, telling the team, and closes the link' do
    post "#{url}/refuse", params: { reason: 'Mudei de ideia' }, headers: headers, as: :json

    expect(contract.reload.status).to eq('refused')
    expect(conversation.messages.activity.last.content).to include('Mudei de ideia')
    post "#{url}/otp", headers: headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'expires the link after its days' do
    contract.update!(expires_at: 1.minute.ago)

    get url, headers: headers, as: :json

    expect(response.parsed_body['status']).to eq('expired')
  end
end
