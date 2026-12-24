require 'rails_helper'

RSpec.describe 'KzChat signatures API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:contact) { create(:contact, account: account, name: 'Maria Silva', phone_number: '+5575999990000') }
  let(:conversation) { create(:conversation, account: account, contact: contact) }
  let(:url) { "/api/v1/accounts/#{account.id}/kz_signatures" }
  let(:template) do
    template = account.kz_signature_templates.new(name: 'Termo SCM', variables: %w[nome_cliente versao_contrato_scm],
                                                  fixed_values: { '{{versao_contrato_scm}}' => 'SCM-2024.12' })
    template.file.attach(io: StringIO.new('docx'), filename: 'termo.docx', content_type: KzSignatureTemplate::DOCX_TYPE)
    template.tap(&:save!)
  end

  before { create(:inbox_member, user: agent, inbox: conversation.inbox) }

  it 'answers only while the account has the KzSign (off when its plan leaves it out)' do
    account.disable_features!(:kz_signature)

    get "#{url}/status", headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:not_found)
  end

  it 'fills a model for the conversation, fixed values first, and lists the contact contracts' do
    ready_kz_signature(account)
    kz_signature_request(conversation)

    get "#{url}/templates/#{template.id}", params: { conversation_id: conversation.display_id }, headers: agent.create_new_auth_token, as: :json

    fields = response.parsed_body['fields'].to_h { |field| [field['variable'], field.slice('value', 'required')] }
    expect(fields).to eq('{{nome_cliente}}' => { 'value' => 'Maria Silva', 'required' => true },
                         '{{versao_contrato_scm}}' => { 'value' => 'SCM-2024.12', 'required' => false })

    get url, params: { conversation_id: conversation.display_id }, headers: agent.create_new_auth_token, as: :json
    expect(response.parsed_body['payload'].first).to include('name' => 'Termo SCM', 'status' => 'pending')
  end

  it 'sends a contract from a model' do
    ready_kz_signature(account)
    client = instance_double(KzSignature::Client, render: '%PDF-1.4 termo')
    allow(KzSignature::Client).to receive(:new).and_return(client)

    post url, params: { conversation_id: conversation.display_id, template_id: template.id, signer_name: 'Maria Silva',
                        answers: [{ variable: '{{nome_cliente}}', value: 'Maria Silva' }] },
              headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body).to include('name' => 'Termo SCM', 'status' => 'pending')
    expect(account.kz_signature_requests.last.sent_by).to eq(agent.available_name)
  end

  it 'reads the client name written in a PDF about to be sent, for the signer field' do
    ready_kz_signature(account)
    text = { text: "Nome / Razão social MARIA SILVA SANTOS\nCPF / CNPJ 0" }.to_json
    stub_request(:post, %r{/text\z}).to_return(status: 200, headers: { 'Content-Type' => 'application/json' }, body: text)
    pdf = Rack::Test::UploadedFile.new(StringIO.new('%PDF-1.7 termo'), 'application/pdf', original_filename: 'termo.pdf')

    post "#{url}/pdf_signer", params: { file: pdf }, headers: agent.create_new_auth_token

    expect(response.parsed_body).to eq('name' => 'MARIA SILVA SANTOS')
  end

  it 'lets only who sent the contract or an administrator approve an identity the AI refused' do
    ready_kz_signature(account)
    contract = kz_signature_request(conversation, options: { 'whatsapp_code' => true, 'document_photo' => true, 'ai_check' => true,
                                                             'ai_block' => true }, identity_check: { 'failures' => 3 })
    account.kz_signature_setting.update!(ai_credential_id: create(:credential, account: account).id)

    post "#{url}/#{contract.id}/approve_identity", headers: agent.create_new_auth_token, as: :json
    expect(response.parsed_body['error']).to eq(I18n.t('kz_signature.errors.approve_forbidden'))

    admin = create(:user, account: account, role: :administrator)
    post "#{url}/#{contract.id}/approve_identity", headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['identity']).to include('state' => 'ok')
  end

  describe 'canceling a contract' do
    let(:admin) { create(:user, account: account, role: :administrator) }
    let(:other_agent) { create(:user, account: account, role: :agent) }
    let(:contract) { kz_signature_request(conversation, sent_by_user_id: agent.id) }

    before do
      ready_kz_signature(account)
      create(:inbox_member, user: other_agent, inbox: conversation.inbox)
    end

    it 'lets who sent it cancel with a reason, closing the link and noting it' do
      post "#{url}/#{contract.id}/cancel", params: { reason: '' }, headers: agent.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)

      post "#{url}/#{contract.id}/cancel", params: { reason: 'Dados errados' }, headers: agent.create_new_auth_token, as: :json

      expect(response.parsed_body).to include('status' => 'canceled', 'cancelable' => false)
      expect(contract.reload.open?).to be(false)
      expect(contract.events.last).to include('event' => 'canceled', 'reason' => 'Dados errados', 'by' => agent.available_name)
      expect(conversation.messages.activity.last.content).to include('Termo SCM', 'Dados errados', 'KzSign')
      expect(conversation.messages.outgoing).to be_empty
    end

    it 'refuses other agents and lets administrators cancel, telling the customer when asked' do
      post "#{url}/#{contract.id}/cancel", params: { reason: 'X' }, headers: other_agent.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(contract.reload.status).to eq('pending')

      post "#{url}/#{contract.id}/cancel", params: { reason: 'Cliente desistiu', notify_customer: true },
                                           headers: admin.create_new_auth_token, as: :json

      expect(contract.reload.status).to eq('canceled')
      expect(conversation.messages.outgoing.last.content).to include('Termo SCM')
    end
  end
end
