require 'rails_helper'

RSpec.describe 'Public KzSign QR Code check', type: :request do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:contract) do
    kz_signature_request(conversation, status: 'signed', signed_at: Time.current).tap do |request|
      request.signed_pdf.attach(io: StringIO.new('%PDF-1.4 sealed'), filename: 'termo-assinado.pdf', content_type: 'application/pdf')
    end
  end
  let(:url) { "/public/api/v1/kz_signature_checks/#{contract.verify_token}" }
  let(:iti) { { _format: 'application/validador-iti+json' } }

  before { account.enable_features!(:kz_signature) }

  it 'gives the ITI validator the signed PDF only with the access code printed beside the QR Code' do
    get url, params: iti.merge(_secretCode: 'WRONG-CODE')
    expect(response).to have_http_status(:unauthorized)

    get url, params: iti.merge(_secretCode: contract.access_code.downcase)
    document_url = response.parsed_body.dig('prescription', 'signatureFiles', 0, 'url')
    expect(response.parsed_body['version']).to eq('1.0.0')
    expect(document_url).to include("#{contract.verify_token}/document")

    get document_url.sub(%r{\Ahttps?://[^/]+}, '')
    expect(response.body).to eq('%PDF-1.4 sealed')
  end

  it 'accepts the format with the "+" unencoded, as the ITI validator sends it' do
    get "#{url}?_secretCode=#{contract.access_code}&_format=application/validador-iti+json"

    expect(response.parsed_body.dig('prescription', 'signatureFiles', 0, 'url')).to include("#{contract.verify_token}/document")
  end

  it 'sends a plain QR Code scan to the validator and hides contracts not signed' do
    get url
    expect(response).to redirect_to('https://validar.iti.gov.br/')

    contract.update!(status: 'pending')
    get url, params: iti.merge(_secretCode: contract.access_code)
    expect(response).to have_http_status(:not_found)
  end
end
