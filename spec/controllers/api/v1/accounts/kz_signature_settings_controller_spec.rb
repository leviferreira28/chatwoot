require 'rails_helper'

RSpec.describe 'KzChat signature settings API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/kz_signature_setting" }
  let(:client) { instance_double(KzSignature::Client) }
  let(:certificate) { Rack::Test::UploadedFile.new('spec/assets/avatar.png', 'application/x-pkcs12') }

  before do
    account.enable_features!(:kz_signature)
    allow(KzSignature::Client).to receive(:new).and_return(client)
  end

  it 'is only for administrators' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it 'keeps a certificate kzsign accepted, showing only who it belongs to and until when' do
    allow(client).to receive(:certificate).and_return('subject' => 'KZNET:123', 'issuer' => 'AC TESTE',
                                                      'not_after' => 1.year.from_now.iso8601)

    patch url, params: { certificate: certificate, password: 'senha-do-a1', link_days: 5 }, headers: admin.create_new_auth_token

    expect(response.parsed_body).to include('ready' => true, 'certificate_subject' => 'KZNET:123', 'link_days' => 5)
    expect(response.body).not_to include('senha-do-a1')
    expect(KzSignatureSetting.for(account).certificate_password).to eq('senha-do-a1')
  end

  it 'refuses a certificate kzsign could not open' do
    allow(client).to receive(:certificate).and_raise(KzSignature::Client::Error, 'invalid certificate or password')

    patch url, params: { certificate: certificate, password: 'errada' }, headers: admin.create_new_auth_token

    expect(response).to have_http_status(:unprocessable_entity)
    expect(KzSignatureSetting.for(account)).not_to be_persisted
  end

  describe 'turning off and removing' do
    let(:conversation) { create(:conversation, account: account) }

    before { ready_kz_signature(account) }

    it 'keeps the steps for PDF contracts, refusing a choice without any code' do
      options = KzSignatureTemplate::OPTIONS.merge('selfie' => true, 'location' => false)
      patch url, params: { pdf_options: options.to_json }, headers: admin.create_new_auth_token
      expect(response.parsed_body['pdf_options']).to eq(options)

      patch url, params: { pdf_options: options.merge('whatsapp_code' => false).to_json }, headers: admin.create_new_auth_token
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'keeps the AI credential and model of the identity check, only one that reads images and belongs to the account' do
      vision = create(:credential, account: account, provider: 'gemini')
      patch url, params: { ai_credential_id: vision.id, ai_model: 'gemini-2.5-flash' }, headers: admin.create_new_auth_token
      expect(response.parsed_body).to include('ai_credential_id' => vision.id, 'ai_model' => 'gemini-2.5-flash')

      other = create(:credential, account: create(:account))
      patch url, params: { ai_credential_id: other.id }, headers: admin.create_new_auth_token
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'keeps for how many days the refused photos stay in the note, from 1 to 30' do
      patch url, params: { refused_photos_days: 3 }, headers: admin.create_new_auth_token
      expect(response.parsed_body['refused_photos_days']).to eq(3)

      patch url, params: { refused_photos_days: 31 }, headers: admin.create_new_auth_token
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'stops new sends while off' do
      patch url, params: { enabled: false }, headers: admin.create_new_auth_token

      expect(response.parsed_body).to include('enabled' => false, 'configured' => true, 'ready' => false)
    end

    it 'removes the certificate only once no contract is waiting or being sealed' do
      contract = kz_signature_request(conversation)

      delete url, headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['error']).to include('1')

      contract.update!(status: 'canceled')
      delete url, headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:ok)
      expect(KzSignatureSetting.for(account).certificate?).to be(false)
    end
  end
end
