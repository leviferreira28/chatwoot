require 'rails_helper'

RSpec.describe KzSignature::IdentityGate do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:credential) { create(:credential, account: account) }
  let(:options) { { 'whatsapp_code' => true, 'document_photo' => true, 'ai_check' => true, 'ai_block' => true } }
  let(:request) { kz_signature_request(conversation, document_type: 'cnh', options: options) }
  let(:photos) { KzSignature::Photos.new(request) }

  before do
    ready_kz_signature(account).update!(ai_credential_id: credential.id)
    request.document_front.attach(io: StringIO.new("\xFF\xD8\xFF cnh".b), filename: 'f.jpeg', content_type: 'image/jpeg')
    request.record_event!('photo_document_front')
  end

  it 'holds the signature while the photos are checked and when they do not match, until they are taken again' do
    gate = described_class.new(request)
    expect(gate.state).to eq('checking')
    expect(photos.sign_error).to eq(I18n.t('kz_signature.errors.identity'))

    request.update!(identity_check: { 'photos' => photos.fingerprint, 'result' => 'mismatch', 'failures' => 1 })
    expect(described_class.new(request).state).to eq('mismatch')

    request.update!(identity_check: { 'photos' => photos.fingerprint, 'result' => 'attention', 'failures' => 1 })
    expect(described_class.new(request).state).to eq('ok')
    expect(photos.sign_error).to be_nil
  end

  it 'locks the contract after three mismatches, also for new photos' do
    request.update!(identity_check: { 'photos' => photos.fingerprint, 'result' => 'mismatch', 'failures' => 3 })

    expect(described_class.new(request).state).to eq('locked')
    expect { photos.store!('document_front', StringIO.new("\xFF\xD8\xFF nova".b), nil) }
      .to raise_error(KzSignature::Photos::Error, I18n.t('kz_signature.errors.identity_locked'))
  end

  it 'lets the customer go on when the check takes too long or the model does not block' do
    travel(4.minutes) { expect(described_class.new(request).state).to eq('ok') }

    request.update!(options: options.merge('ai_block' => false))
    expect(described_class.new(request).state).to eq('none')
  end
end
