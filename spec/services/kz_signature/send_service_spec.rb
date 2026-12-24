require 'rails_helper'

RSpec.describe KzSignature::SendService do
  let(:account) { create(:account) }
  let(:contact) { create(:contact, account: account, name: 'Maria Silva', phone_number: '+5575999990000') }
  let(:conversation) { create(:conversation, account: account, contact: contact) }
  let(:client) { instance_double(KzSignature::Client) }
  let(:template) do
    template = account.kz_signature_templates.new(name: 'Termo SCM', variables: %w[nome_cliente], options: { 'location' => true })
    template.file.attach(io: StringIO.new('docx'), filename: 'termo.docx', content_type: KzSignatureTemplate::DOCX_TYPE)
    template.tap(&:save!)
  end

  before do
    ready_kz_signature(account)
    allow(KzSignature::Client).to receive(:new).and_return(client)
  end

  it 'renders the model with the checked values, keeps its options and sends the link with a note' do
    allow(client).to receive(:render).with('docx', { 'nome_cliente' => 'Maria Silva' }).and_return('%PDF-1.4 termo')

    request = described_class.new(conversation: conversation, template: template, signer_name: 'Maria Silva', sent_by: 'Levi',
                                  answers: [{ 'variable' => '{{nome_cliente}}', 'value' => 'Maria Silva' }]).perform

    expect(request).to have_attributes(name: 'Termo SCM', status: 'pending', signer_phone: '+5575999990000',
                                       original_sha256: Digest::SHA256.hexdigest('%PDF-1.4 termo'))
    expect(request.settings).to include('whatsapp_code' => true, 'location' => true)
    expect(request.original_pdf.download).to eq('%PDF-1.4 termo')
    expect(request.events.pluck('event')).to eq(['created'])
    expect(conversation.messages.outgoing.last.content).to include(request.link_url, 'Termo SCM')
    expect(conversation.messages.activity.last.content).to include('Termo SCM', 'Levi')
  end

  it 'sends an uploaded PDF asking for the WhatsApp code by default' do
    request = described_class.new(conversation: conversation, pdf: '%PDF-1.4 hubsoft', name: 'Contrato HubSoft', signer_name: 'Maria Silva',
                                  sent_by: 'Levi').perform

    expect(request).to have_attributes(name: 'Contrato HubSoft', kz_signature_template: nil, options: KzSignatureTemplate::OPTIONS)
  end

  it 'takes the options changed for this send and checks them' do
    request = described_class.new(conversation: conversation, pdf: '%PDF', name: 'X', signer_name: 'Maria', sent_by: 'Levi',
                                  options: { 'location' => true }).perform
    expect(request.location_required?).to be(true)

    expect do
      described_class.new(conversation: conversation, pdf: '%PDF', name: 'X', signer_name: 'Maria', sent_by: 'Levi',
                          options: { 'whatsapp_code' => false }).perform
    end.to raise_error(described_class::Error, I18n.t('kz_signature.errors.options.code'))
    expect do
      described_class.new(conversation: conversation, pdf: '%PDF', name: 'X', signer_name: 'Maria', sent_by: 'Levi',
                          options: { 'email_code' => true }).perform
    end.to raise_error(described_class::Error, I18n.t('kz_signature.errors.no_email'))
  end

  it 'refuses without a valid certificate' do
    KzSignatureSetting.for(account).update!(certificate_expires_at: 1.day.ago)

    expect do
      described_class.new(conversation: conversation, pdf: '%PDF', name: 'X', signer_name: 'Maria', sent_by: 'Levi').perform
    end.to raise_error(described_class::Error, /certificado A1|A1 certificate/)
    expect(KzSignatureRequest.count).to eq(0)
  end
end
