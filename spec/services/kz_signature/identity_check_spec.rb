require 'rails_helper'

RSpec.describe KzSignature::IdentityCheck do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:credential) { create(:credential, account: account, default_model: 'gpt-4o-mini') }
  let(:request) do
    kz_signature_request(conversation, document_type: 'cnh', answers: [{ 'variable' => '{{cpf_cliente}}', 'value' => '123.456.789-09' }],
                                       options: { 'whatsapp_code' => true, 'document_photo' => true, 'selfie' => true, 'ai_check' => true })
  end
  let(:completions) { 'https://api.openai.com/v1/chat/completions' }
  let(:json_headers) { { 'Content-Type' => 'application/json' } }

  def answer(json)
    { status: 200, headers: { 'Content-Type' => 'application/json' }, body: { choices: [{ message: { content: json } }] }.to_json }
  end

  before do
    ready_kz_signature(account).update!(ai_credential_id: credential.id)
    request.document_front.attach(io: StringIO.new("\xFF\xD8\xFF cnh".b), filename: 'f.jpeg', content_type: 'image/jpeg')
    request.selfie.attach(io: StringIO.new("\xFF\xD8\xFF selfie".b), filename: 's.jpeg', content_type: 'image/jpeg')
    stub_request(:post, %r{/text\z}).to_return(status: 200, headers: json_headers, body: { text: '' }.to_json)
    marked = { image: Base64.strict_encode64("\xFF\xD8\xFF marcada".b) }.to_json
    stub_request(:post, %r{/watermark\z}).to_return(status: 200, headers: json_headers, body: marked)
  end

  it 'sends the document, the selfie and the contract data, keeps the result and warns the team in a private note' do
    json = '{"rosto": "nao_confere", "nome": "confere", "resultado": "nao_confere", "motivo": "Rosto diferente do documento."}'
    stub_request(:post, completions).to_return(answer("```json #{json} ```"))

    described_class.new(request).perform

    sent = a_request(:post, completions).with do |http|
      body = JSON.parse(http.body)
      content = body.dig('messages', 1, 'content')
      body['model'] == 'gpt-4o-mini' && content.first['text'].include?('123.456.789-09') && content.count { |part| part['type'] == 'image_url' } == 2
    end
    expect(sent).to have_been_made.once
    expect(request.reload.identity_check).to include('result' => 'mismatch', 'reason' => 'Rosto diferente do documento.')
    note = conversation.messages.last
    expect(note).to have_attributes(private: true, message_type: 'outgoing')
    expect(note.content).to include('Termo SCM', 'Rosto diferente do documento.', "#{I18n.t('kz_signature.identity_check.checks.face')}: ")
  end

  it 'checks the same photos only once and reports when the AI fails, without stopping anything' do
    stub_request(:post, completions).to_return(status: 500, body: { error: { message: 'fora do ar' } }.to_json,
                                               headers: { 'Content-Type' => 'application/json' })

    2.times { described_class.new(request.reload).perform }

    expect(a_request(:post, completions)).to have_been_made.once
    expect(request.reload.identity_check['result']).to eq('unchecked')
    expect(conversation.messages.where(private: true).count).to eq(1)
  end

  it 'does nothing when the model does not ask for it or no credential was picked' do
    request.update!(options: request.options.merge('ai_check' => false))
    described_class.new(request).perform

    request.update!(options: request.options.merge('ai_check' => true))
    account.kz_signature_setting.update!(ai_credential_id: nil)
    described_class.new(request).perform

    expect(conversation.messages.where(private: true)).to be_empty
  end

  it 'reads the CPF and the name written in a contract sent as PDF, as from HubSoft' do
    request.update!(answers: [])
    text = "Representante CPF 99988877766\nNome / Razão social MARIA SILVA SANTOS\nCPF / CNPJ 01234567890\nRG 9"
    stub_request(:post, %r{/text\z}).to_return(status: 200, headers: json_headers, body: { text: text }.to_json)
    stub_request(:post, completions).to_return(answer('{"resultado": "confere", "motivo": "Tudo confere."}'))

    described_class.new(request).perform

    sent = a_request(:post, completions).with do |http|
      http.body.include?('CPF no contrato: 01234567890') && http.body.include?('Nome escrito no contrato: MARIA SILVA SANTOS')
    end
    expect(sent).to have_been_made.once
  end

  it 'uses the CPF saved on the contact when the contract has none' do
    request.update!(answers: [])
    stub_request(:post, %r{/text\z}).to_return(status: 200, headers: json_headers, body: { text: 'Contrato sem documento' }.to_json)
    request.contact.update!(custom_attributes: { 'cpf_cnpj' => '987.654.321-00' })
    stub_request(:post, completions).to_return(answer('{"resultado": "confere", "motivo": "Tudo confere."}'))

    described_class.new(request).perform

    expect(a_request(:post, completions).with { |http| http.body.include?('987.654.321-00') }).to have_been_made.once
    expect(request.reload.identity_check['result']).to eq('match')
  end

  it 'counts the mismatches when the model blocks the signature and locks it at the third, telling the team' do
    request.update!(options: request.options.merge('ai_block' => true), identity_check: { 'failures' => 2 })
    stub_request(:post, completions).to_return(answer('{"rosto": "nao_confere", "resultado": "nao_confere", "motivo": "Outra pessoa."}'))

    described_class.new(request).perform

    expect(request.reload.identity_check['failures']).to eq(3)
    expect(KzSignature::Photos.new(request).taken).to be_empty
    expect(KzSignature::IdentityGate.new(request).state).to eq('locked')
    expect(conversation.messages.last.content).to include(I18n.t('kz_signature.identity_check.locked', count: 3))
  end

  it 'asks for all the photos again after a mismatch that holds the signature, keeping the refused ones for the team' do
    request.update!(options: request.options.merge('ai_block' => true))
    stub_request(:post, completions).to_return(answer('{"rosto": "nao_confere", "resultado": "nao_confere", "motivo": "Outra pessoa."}'))

    described_class.new(request).perform

    expect(request.reload.identity_check).to include('failures' => 1, 'retake' => true)
    expect(KzSignature::Photos.new(request).taken).to be_empty
    expect(KzSignature::IdentityGate.new(request).state).to eq('mismatch')
    note = conversation.messages.last
    expect(note.attachments.count).to eq(2)
    expect(note.content).to include(I18n.t('kz_signature.identity_check.retention', days: 7))
    expect(request.identity_check['refused_notes']).to eq([note.id])
  end

  it 'lets the team approve the identity the AI refused, the customer signing with the photos sent' do
    request.update!(options: request.options.merge('ai_block' => true))
    stub_request(:post, completions).to_return(answer('{"rosto": "nao_confere", "resultado": "nao_confere", "motivo": "Foto escura."}'))
    described_class.new(request).perform
    sender = create(:user, account: account, role: :agent)
    request.update!(sent_by_user_id: sender.id)

    KzSignature::IdentityApproval.new(contract: request.reload, user: sender).perform

    expect(KzSignature::IdentityGate.new(request.reload).state).to eq('ok')
    expect(KzSignature::Photos.new(request).sign_error).to be_nil
    expect(conversation.messages.last.content).to include(sender.available_name)
  end
end
