require 'rails_helper'

RSpec.describe 'Public KzChat signature API', type: :request do
  let(:account) { create(:account) }
  let(:contact) { create(:contact, account: account, name: 'Maria Silva', phone_number: '+5575999990000') }
  let(:conversation) { create(:conversation, account: account, contact: contact) }
  let(:contract) { kz_signature_request(conversation) }
  let(:url) { "/public/api/v1/kz_signatures/#{contract.token}" }
  let(:png) { "data:image/png;base64,#{Base64.strict_encode64(File.binread('spec/assets/avatar.png'))}" }

  it 'shows the contract and its PDF to whoever has the link, noting the first visit' do
    get url, as: :json

    expect(response.parsed_body).to include('name' => 'Termo SCM', 'status' => 'pending', 'otp_required' => true, 'phone_end' => '0000')
    expect(contract.reload.events.pluck('event')).to eq(['opened'])

    get "#{url}/document"
    expect(response.body).to eq('%PDF-1.4 original')

    get '/public/api/v1/kz_signatures/wrong-token', as: :json
    expect(response).to have_http_status(:not_found)
  end

  it 'signs only after the code, with the consent and a drawing, then seals it in the background' do
    post "#{url}/sign", params: { accepted: true, signature: png }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    contract.update!(otp_verified_at: Time.current)
    post "#{url}/sign", params: { accepted: false, signature: png }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    expect { post "#{url}/sign", params: { accepted: true, signature: png }, as: :json }.to have_enqueued_job(KzSignature::FinalizeJob)
    expect(contract.reload).to have_attributes(status: 'signing', signed_at: be_present)
    expect(contract.signature_image).to be_attached
    expect(contract.events.pluck('event')).to eq(%w[consent signed])
  end

  it 'takes a typed name instead of a drawing when the model has no code' do
    contract.update!(options: { 'otp' => false })

    post "#{url}/sign", params: { accepted: true, typed_name: 'Maria Silva' }, as: :json

    expect(response.parsed_body['status']).to eq('signing')
    expect(contract.reload.events.last).to include('event' => 'signed', 'typed_name' => 'Maria Silva')
  end

  it 'lets the customer refuse, telling the team, and closes the link' do
    post "#{url}/refuse", params: { reason: 'Mudei de ideia' }, as: :json

    expect(contract.reload.status).to eq('refused')
    expect(conversation.messages.activity.last.content).to include('Mudei de ideia')
    post "#{url}/otp", as: :json
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'expires the link after its days' do
    contract.update!(expires_at: 1.minute.ago)

    get url, as: :json

    expect(response.parsed_body['status']).to eq('expired')
  end
end
