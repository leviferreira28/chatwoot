require 'rails_helper'

RSpec.describe Zapsign::SendContractService do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:contact) { create(:contact, account: account, name: 'Maria Silva', phone_number: '+5575999990000') }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, contact: contact) }
  let(:api) { 'https://api.zapsign.com.br/api/v1' }
  let(:json) { { 'Content-Type' => 'application/json' } }
  let(:answers) { [{ 'variable' => '{{NOME COMPLETO}}', 'value' => 'Maria Silva' }] }

  def service
    described_class.new(conversation: conversation, template_token: 'tpl-1', template_name: 'Termo de Adesão Fibra', answers: answers,
                        signer_name: 'Maria Silva', sent_by: 'Levi')
  end

  before { create(:credential, account: account, provider: 'zapsign', name: 'ZapSign', api_key: 'zs-token-123456') }

  it 'creates the contract from the model, follows it and sends the signing link in the conversation' do
    created = stub_request(:post, "#{api}/models/create-doc/")
              .with(headers: { 'Authorization' => 'Bearer zs-token-123456' },
                    body: hash_including('template_id' => 'tpl-1', 'signer_phone_number' => '75999990000',
                                         'data' => [{ 'de' => '{{NOME COMPLETO}}', 'para' => 'Maria Silva' }]))
              .to_return(status: 200, headers: json,
                         body: { token: 'doc-1', signers: [{ token: 'sig-1', sign_url: 'https://app.zapsign.com.br/verificar/sig-1' }] }.to_json)
    followed = stub_request(:post, "#{api}/user/company/webhook/")
               .with(body: hash_including('doc_token' => 'doc-1', 'url' => a_string_ending_with("/webhooks/zapsign/#{account.id}")))
               .to_return(status: 200, headers: json, body: { id: 9 }.to_json)

    document = service.perform

    expect(created).to have_been_made
    expect(followed).to have_been_made
    expect(document).to have_attributes(doc_token: 'doc-1', status: 'pending', sign_url: 'https://app.zapsign.com.br/verificar/sig-1')
    expect(conversation.messages.outgoing.last.content).to include('https://app.zapsign.com.br/verificar/sig-1', 'Termo de Adesão Fibra')
  end

  it 'sends a contract that is already a filled-in PDF' do
    sent = nil
    uploaded = stub_request(:post, "#{api}/docs/").with { |request| sent = JSON.parse(request.body) }
    uploaded.to_return(status: 200, headers: json, body: { token: 'doc-2', signers: [{ token: 'sig-2' }] }.to_json)
    stub_request(:post, "#{api}/user/company/webhook/").to_return(status: 200, headers: json, body: { id: 10 }.to_json)

    document = described_class.new(conversation: conversation, template_token: 'pdf', template_name: 'Contrato HubSoft', pdf: '%PDF-1.4',
                                   signer_name: 'Maria Silva', sent_by: 'Levi').perform

    expect(uploaded).to have_been_made
    expect(sent).to include('name' => 'Contrato HubSoft', 'base64_pdf' => Base64.strict_encode64('%PDF-1.4'))
    expect(sent['signers'].first).to include('name' => 'Maria Silva', 'phone_number' => '75999990000')
    expect(document).to have_attributes(template_token: 'pdf', sign_url: 'https://app.zapsign.com.br/verificar/sig-2')
  end

  it 'says what ZapSign refused' do
    stub_request(:post, "#{api}/models/create-doc/").to_return(status: 400, headers: json, body: { detail: 'Modelo inválido' }.to_json)

    expect { service.perform }.to raise_error(described_class::Error, /Modelo inválido/)
    expect(ZapsignDocument.count).to eq(0)
  end

  it 'leaves the link to the AI agent reply when asked, keeping the note' do
    stub_request(:post, "#{api}/models/create-doc/")
      .to_return(status: 200, headers: json, body: { token: 'doc-3', signers: [{ token: 'sig-3' }] }.to_json)
    stub_request(:post, "#{api}/user/company/webhook/").to_return(status: 200, headers: json, body: { id: 11 }.to_json)

    described_class.new(conversation: conversation, template_token: 'tpl-1', template_name: 'Termo SCM', answers: answers,
                        signer_name: 'Maria Silva', sent_by: 'Júlia', notify_customer: false).perform

    expect(conversation.messages.outgoing).to be_empty
    expect(conversation.messages.activity.last.content).to include('Termo SCM', 'Júlia')
  end
end
