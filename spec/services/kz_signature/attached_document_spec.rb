require 'rails_helper'

RSpec.describe KzSignature::AttachedDocument do
  let(:client) { instance_double(KzSignature::Client) }

  def upload(content, name, type = 'application/octet-stream')
    Rack::Test::UploadedFile.new(StringIO.new(content), type, original_filename: name)
  end

  before { allow(KzSignature::Client).to receive(:new).and_return(client) }

  it 'takes a PDF as it is and turns a Word file into PDF, by the content and not the type sent' do
    expect(described_class.new(upload('%PDF-1.7 termo', 'termo.pdf')).pdf).to eq('%PDF-1.7 termo')

    allow(client).to receive(:render).with("PK\x03\x04 docx".b, {}).and_return('%PDF-1.7 convertido')
    expect(described_class.new(upload("PK\x03\x04 docx", 'Termo.DOCX')).pdf).to eq('%PDF-1.7 convertido')
  end

  it 'refuses other files' do
    expect(described_class.new(upload('texto', 'termo.pdf'))).not_to be_valid
    expect(described_class.new(upload("PK\x03\x04 zip", 'arquivo.zip'))).not_to be_valid
  end
end
