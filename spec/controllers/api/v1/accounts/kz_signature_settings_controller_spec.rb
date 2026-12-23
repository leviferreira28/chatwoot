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
end
