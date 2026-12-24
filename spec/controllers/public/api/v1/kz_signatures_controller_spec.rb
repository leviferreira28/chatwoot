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

    expect(response.parsed_body).to include('name' => 'Termo SCM', 'status' => 'pending', 'location_required' => false,
                                            'codes' => [include('channel' => 'whatsapp', 'to' => '0000', 'done' => false)])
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

  it 'takes a typed name with its picture when the model allows typing' do
    contract.update!(otp_verified_at: Time.current, options: { 'whatsapp_code' => true, 'location' => false, 'draw' => false, 'type' => true })

    post "#{url}/sign", params: { accepted: true, signature: png }, headers: headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    post "#{url}/sign", params: { accepted: true, typed_name: 'Maria Silva', signature: png }, headers: headers, as: :json
    expect(response.parsed_body['status']).to eq('signing')
    expect(contract.reload.events.last).to include('event' => 'signed', 'typed_name' => 'Maria Silva')
    expect(contract.signature_image).to be_attached
  end

  it 'requires the location when the model asks for it' do
    contract.update!(otp_verified_at: Time.current, options: { 'whatsapp_code' => true, 'location' => true })

    post "#{url}/sign", params: { accepted: true, signature: png }, headers: headers, as: :json
    expect(response.parsed_body['error']).to eq(I18n.t('kz_signature.errors.location'))

    location = { latitude: -11.664791, longitude: -38.994915, accuracy: 18.4 }
    post "#{url}/sign", params: { accepted: true, signature: png, location: location }, headers: headers, as: :json
    expect(contract.reload.events.last['location']).to eq('latitude' => -11.66479, 'longitude' => -38.99492, 'accuracy' => 18)
  end

  it 'sends and checks only the code channels the contract asks for' do
    post "#{url}/otp", params: { channel: 'email' }, headers: headers, as: :json

    expect(response).to have_http_status(:bad_request)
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

  it "writes the code message in the account's language" do
    account.update!(locale: 'pt_BR')

    post "#{url}/otp", headers: headers, as: :json

    expect(conversation.messages.outgoing.last.content).to start_with('Seu código')
  end

  it 'takes the document and selfie photos the contract asks for and signs only with all of them' do
    contract.update!(otp_verified_at: Time.current, options: { 'whatsapp_code' => true, 'location' => false, 'document_photo' => true })
    jpeg = Rack::Test::UploadedFile.new(StringIO.new("\xFF\xD8\xFF\xE0 foto".b), 'image/jpeg', original_filename: 'f.jpg')

    post "#{url}/photo", params: { kind: 'selfie', image: jpeg }, headers: headers
    expect(response).to have_http_status(:unprocessable_entity)

    post "#{url}/photo", params: { kind: 'document_front', image: jpeg }, headers: headers
    expect(response).to have_http_status(:unprocessable_entity)

    post "#{url}/document_type", params: { document_type: 'rg' }, headers: headers, as: :json
    expect(response.parsed_body['photos']).to include('document_type' => 'rg', 'document_types' => %w[cnh cin rg digital], 'ai_check' => false)

    post "#{url}/photo", params: { kind: 'document_front', image: jpeg }, headers: headers
    expect(response.parsed_body['photos']).to include('required' => %w[document_front document_back], 'taken' => %w[document_front])

    post "#{url}/sign", params: { accepted: true, signature: png }, headers: headers, as: :json
    expect(response.parsed_body['error']).to eq(I18n.t('kz_signature.errors.photos'))

    post "#{url}/photo", params: { kind: 'document_back', image: jpeg }, headers: headers
    post "#{url}/sign", params: { accepted: true, signature: png }, headers: headers, as: :json
    expect(response.parsed_body['status']).to eq('signing')
    expect(contract.reload.events.pluck('event')).to include('photo_document_front', 'photo_document_back')
  end

  it 'refuses a photo that is not a JPEG or PNG' do
    contract.update!(options: { 'whatsapp_code' => true, 'selfie' => true })
    text = Rack::Test::UploadedFile.new(StringIO.new('nao e foto'), 'image/jpeg', original_filename: 'f.jpg')

    post "#{url}/photo", params: { kind: 'selfie', image: text }, headers: headers

    expect(response.parsed_body['error']).to eq(I18n.t('kz_signature.errors.photo_file'))
  end
end
