require 'rails_helper'

RSpec.describe 'KzChat signature templates API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:url) { "/api/v1/accounts/#{account.id}/kz_signature_templates" }
  let(:client) { instance_double(KzSignature::Client, variables: %w[nome_cliente cpf_cnpj_cliente]) }
  let(:docx) { Rack::Test::UploadedFile.new('spec/assets/sample.pdf', KzSignatureTemplate::DOCX_TYPE, original_filename: 'termo.docx') }

  before do
    account.enable_features!(:kz_signature)
    allow(KzSignature::Client).to receive(:new).and_return(client)
  end

  it 'adds a .docx model with the variables kzsign read and saves its fixed values and options' do
    post url, params: { name: 'Termo SCM', file: docx }, headers: admin.create_new_auth_token

    created = response.parsed_body
    expect(created).to include('name' => 'Termo SCM', 'variables' => %w[nome_cliente cpf_cnpj_cliente], 'options' => { 'otp' => true })

    patch "#{url}/#{created['id']}", params: { fixed_values: { '{{cpf_cnpj_cliente}}' => '1' }.to_json, options: { otp: false }.to_json },
                                     headers: admin.create_new_auth_token
    expect(response.parsed_body).to include('fixed_values' => { '{{cpf_cnpj_cliente}}' => '1' }, 'options' => { 'otp' => false })
  end

  it 'refuses a file that is not a .docx' do
    pdf = Rack::Test::UploadedFile.new('spec/assets/sample.pdf', 'application/pdf')

    post url, params: { name: 'Termo', file: pdf }, headers: admin.create_new_auth_token

    expect(response).to have_http_status(:unprocessable_entity)
    expect(account.kz_signature_templates).to be_empty
  end
end
