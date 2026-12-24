require 'rails_helper'

RSpec.describe KzSignature::Photos do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:request) do
    kz_signature_request(conversation, options: { 'whatsapp_code' => true, 'document_photo' => true, 'selfie' => true },
                                       events: [{ 'event' => 'photo_selfie', 'at' => '2026-12-24T16:40:14Z' }])
  end
  let(:client) { instance_double(KzSignature::Client) }

  it 'asks only for the sides of the document the signer chose, then the selfie' do
    photos = described_class.new(request)
    expect(photos.document_types).to eq(%w[cnh cin rg digital])

    photos.choose_document!('rg', nil)
    expect(photos.required).to eq(%w[document_front document_back selfie])

    request.document_back.attach(io: StringIO.new("\xFF\xD8\xFF verso".b), filename: 'b.jpeg', content_type: 'image/jpeg')
    photos.choose_document!('cnh', nil)
    expect(photos.required).to eq(%w[document_front selfie])
    expect(request.reload.document_back).not_to be_attached
    expect { photos.choose_document!('passport', nil) }.to raise_error(described_class::Error)
  end

  it 'takes the document as a PDF only when the model allows files from the phone' do
    allow(KzSignature::Client).to receive(:new).and_return(client)
    allow(client).to receive(:page_image).and_return('page')
    pdf = StringIO.new('%PDF-1.7 cnh digital')
    request.update!(document_type: 'digital', options: request.options.merge('document_upload' => false))
    expect { described_class.new(request).store!('document_front', pdf, nil) }.to raise_error(described_class::Error)

    request.update!(options: request.options.merge('document_upload' => true))
    described_class.new(request).store!('document_front', StringIO.new('%PDF-1.7 cnh digital'), nil)
    expect(request.document_front.content_type).to eq('application/pdf')
    expect { described_class.new(request).store!('selfie', StringIO.new('%PDF-1.7'), nil) }.to raise_error(described_class::Error)
  end

  it 'refuses a PDF that kzsign cannot open, such as one with a password' do
    allow(KzSignature::Client).to receive(:new).and_return(client)
    allow(client).to receive(:page_image).and_raise(KzSignature::Client::Error, 'kzsign: 422')
    request.update!(document_type: 'digital')

    expect { described_class.new(request).store!('document_front', StringIO.new('%PDF-1.7 senha'), nil) }
      .to raise_error(described_class::Error, I18n.t('kz_signature.errors.photo_file'))
    expect(request.reload.document_front).not_to be_attached
  end

  it 'marks the photos sent with CONFIDENCIAL and when each one was sent' do
    request.selfie.attach(io: StringIO.new("\xFF\xD8\xFF selfie".b), filename: 'selfie.jpeg', content_type: 'image/jpeg')
    allow(client).to receive(:watermark).and_return('marked')

    marked = described_class.new(request).marked(client)

    expect(client).to have_received(:watermark).with("\xFF\xD8\xFF selfie".b, [I18n.t('kz_signature.audit.confidential'), '24/12/2026 13:40:14'])
    expect(marked.keys).to eq(%w[selfie])
    expect(marked['selfie'][:image]).to eq('marked')
  end

  it 'checks the identity with AI once all the photos are in, when the model asks for it' do
    request.update!(document_type: 'cnh', options: request.options.merge('ai_check' => true))
    jpeg = -> { StringIO.new("\xFF\xD8\xFF foto".b) }

    expect { described_class.new(request).store!('document_front', jpeg.call, nil) }.not_to have_enqueued_job(KzSignature::IdentityCheckJob)
    expect { described_class.new(request).store!('selfie', jpeg.call, nil) }.to have_enqueued_job(KzSignature::IdentityCheckJob).with(request.id)
  end
end
