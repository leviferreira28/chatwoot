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
    expect(created).to include('name' => 'Termo SCM', 'variables' => %w[nome_cliente cpf_cnpj_cliente], 'options' => KzSignatureTemplate::OPTIONS)

    options = KzSignatureTemplate::OPTIONS.merge('email_code' => true, 'whatsapp_code' => false, 'location' => true)
    patch "#{url}/#{created['id']}", params: { fixed_values: { '{{cpf_cnpj_cliente}}' => '1' }.to_json, options: options.to_json },
                                     headers: admin.create_new_auth_token
    expect(response.parsed_body).to include('fixed_values' => { '{{cpf_cnpj_cliente}}' => '1' }, 'options' => options)

    patch "#{url}/#{created['id']}", params: { options: options.merge('email_code' => false).to_json }, headers: admin.create_new_auth_token
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'refuses a file that is not a .docx' do
    pdf = Rack::Test::UploadedFile.new('spec/assets/sample.pdf', 'application/pdf')

    post url, params: { name: 'Termo', file: pdf }, headers: admin.create_new_auth_token

    expect(response).to have_http_status(:unprocessable_entity)
    expect(account.kz_signature_templates).to be_empty
  end

  it 'marks a model for a kind of term of the AI, taking it from the model that had it' do
    first = account.kz_signature_templates.new(name: 'Termo A', ai_group: 'scm')
    first.file.attach(io: StringIO.new('docx'), filename: 'a.docx', content_type: KzSignatureTemplate::DOCX_TYPE)
    first.save!
    second = account.kz_signature_templates.new(name: 'Termo B')
    second.file.attach(io: StringIO.new('docx'), filename: 'b.docx', content_type: KzSignatureTemplate::DOCX_TYPE)
    second.save!

    patch "#{url}/#{second.id}", params: { ai_group: 'scm' }, headers: admin.create_new_auth_token

    expect(response.parsed_body['ai_group']).to eq('scm')
    expect(first.reload.ai_group).to be_nil

    patch "#{url}/#{second.id}", params: { ai_group: 'outro' }, headers: admin.create_new_auth_token
    expect(response).to have_http_status(:unprocessable_entity)
  end
end
