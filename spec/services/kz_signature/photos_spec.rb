require 'rails_helper'

RSpec.describe KzSignature::Photos do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:request) do
    kz_signature_request(conversation, options: { 'whatsapp_code' => true, 'document_photo' => true, 'selfie' => true },
                                       events: [{ 'event' => 'photo_selfie', 'at' => '2026-12-24T16:40:14Z' }])
  end
  let(:client) { instance_double(KzSignature::Client) }

  it 'asks for the document front and back and the selfie, in that order' do
    expect(described_class.new(request).required).to eq(%w[document_front document_back selfie])
  end

  it 'marks the photos sent with CONFIDENCIAL and when each one was sent' do
    request.selfie.attach(io: StringIO.new("\xFF\xD8\xFF selfie".b), filename: 'selfie.jpeg', content_type: 'image/jpeg')
    allow(client).to receive(:watermark).and_return('marked')

    marked = described_class.new(request).marked(client)

    expect(client).to have_received(:watermark).with("\xFF\xD8\xFF selfie".b, [I18n.t('kz_signature.audit.confidential'), '24/12/2026 13:40:14'])
    expect(marked.keys).to eq(%w[selfie])
    expect(marked['selfie'][:image]).to eq('marked')
  end
end
