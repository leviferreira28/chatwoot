# The QR Code of a signed KzSign contract, read by the ITI validator (validar.iti.gov.br,
# Guia do Desenvolvedor, cap. IV): it adds _format and the access code printed beside the QR
# Code (_secretCode) and gets the address of the signed PDF, which it fetches and validates.
# Without the access code nothing is shown; someone who just scans the QR Code with the
# phone camera is sent to the validator.
class Public::Api::V1::KzSignatureChecksController < PublicController
  ITI_FORMAT = 'application/validador-iti+json'.freeze
  VALIDATOR_URL = 'https://validar.iti.gov.br/'.freeze

  before_action :fetch_contract

  def show
    return redirect_to(VALIDATOR_URL, allow_other_host: true) unless iti_request?
    return head :unauthorized unless @contract.access_code?(params[:_secretCode])

    render json: { version: '1.0.0', prescription: { signatureFiles: [{ url: document_url }] } }
  end

  def document
    return head :unauthorized unless @contract.access_code?(params[:_secretCode])

    file = @contract.signed_pdf
    send_data file.blob.open(&:read), type: 'application/pdf', disposition: 'inline', filename: file.filename.to_s
  end

  private

  # The validator sends the "+" of the format unencoded, which arrives as a space
  def iti_request?
    params[:_format].to_s.tr(' ', '+') == ITI_FORMAT
  end

  def fetch_contract
    @contract = KzSignatureRequest.find_by!(verify_token: params[:id].to_s.presence || '-', status: 'signed')
    raise ActiveRecord::RecordNotFound unless @contract.signed_pdf.attached? && @contract.account.feature_enabled?('kz_signature')
  end

  def document_url
    "#{@contract.verify_url}/document?#{{ _secretCode: params[:_secretCode] }.to_query}"
  end
end
