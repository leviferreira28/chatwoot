# The customer's side of the Assinatura KzChat (the page /assinar#<token>): the contract, the
# code sent to their WhatsApp, the signature and the refusal. The token is the only key and
# comes in the X-Signature-Token header, so it never shows in a URL or a log; each step goes
# to the contract's audit trail with its time, IP and device.
class Public::Api::V1::KzSignaturesController < PublicController
  MAX_SIGNATURE_BYTES = 500.kilobytes
  PNG_DATA_URL = %r{\Adata:image/png;base64,([A-Za-z0-9+/=]+)\z}

  before_action :fetch_request
  before_action :ensure_open, only: [:otp, :verify, :sign, :refuse]

  def show
    @signature_request.record_event!('opened', request) if first_visit_from_here?
    render json: present
  end

  # The contract to read: the signed one once sealed
  def document
    file = @signature_request.signed_pdf.attached? ? @signature_request.signed_pdf : @signature_request.original_pdf
    send_data file.download, type: 'application/pdf', disposition: 'inline', filename: file.filename.to_s
  end

  def otp
    KzSignature::Otp.new(@signature_request).deliver!(request)
    render json: present
  rescue KzSignature::Otp::Error => e
    render json: { error: e.message, code: e.code }, status: :unprocessable_entity
  end

  def verify
    KzSignature::Otp.new(@signature_request).verify!(params[:code], request)
    render json: present
  rescue KzSignature::Otp::Error => e
    render json: { error: e.message, code: e.code }, status: :unprocessable_entity
  end

  def sign
    error = sign_error
    return render json: { error: error }, status: :unprocessable_entity if error

    store_signature
    KzSignature::FinalizeJob.perform_later(@signature_request.id)
    render json: present
  end

  def refuse
    @signature_request.update!(status: 'refused')
    @signature_request.record_event!('refused', request, 'reason' => params[:reason].to_s.first(500))
    note(I18n.t('kz_signature.notes.refused', contract: @signature_request.name, reason: params[:reason].to_s.first(500)))
    render json: present
  end

  private

  def fetch_request
    token = request.headers['X-Signature-Token'].to_s
    @signature_request = KzSignatureRequest.find_by!(token: token.presence || '-')
    @signature_request.update!(status: 'expired') if @signature_request.status == 'pending' && @signature_request.expires_at.past?
  end

  def ensure_open
    render json: { error: I18n.t('kz_signature.errors.closed') }, status: :unprocessable_entity unless @signature_request.open?
  end

  def first_visit_from_here?
    @signature_request.events.none? { |event| event['event'] == 'opened' && event['ip'] == request.remote_ip }
  end

  def sign_error
    return I18n.t('kz_signature.errors.otp_first') unless @signature_request.otp_done?
    return I18n.t('kz_signature.errors.consent') unless ActiveModel::Type::Boolean.new.cast(params[:accepted])
    return I18n.t('kz_signature.errors.signature') if typed_name.blank? && signature_png.nil?

    nil
  end

  def typed_name
    params[:typed_name].to_s.strip.first(120)
  end

  def signature_png
    @signature_png ||= begin
      match = params[:signature].to_s.match(PNG_DATA_URL)
      data = match && Base64.decode64(match[1])
      data if data.present? && data.bytesize <= MAX_SIGNATURE_BYTES && data.start_with?("\x89PNG".b)
    end
  end

  def store_signature
    @signature_request.signature_image.attach(io: StringIO.new(signature_png), filename: 'assinatura.png', content_type: 'image/png') if signature_png
    @signature_request.record_event!('consent', request)
    @signature_request.update!(status: 'signing', signed_at: Time.current)
    @signature_request.record_event!('signed', request, { 'typed_name' => typed_name.presence, 'location' => location }.compact)
  end

  # Where the customer was, only if they allowed the browser to tell
  def location
    lat = params.dig(:location, :latitude)
    lng = params.dig(:location, :longitude)
    return if lat.blank? || lng.blank?

    { 'latitude' => lat.to_f.round(5), 'longitude' => lng.to_f.round(5), 'accuracy' => params.dig(:location, :accuracy).to_f.round }
  end

  def note(content)
    conversation = @signature_request.conversation
    conversation.messages.create!(account: conversation.account, inbox: conversation.inbox, message_type: :activity, content: content)
  end

  def present
    contract = @signature_request
    {
      name: contract.name, company: contract.account.name, signer_name: contract.signer_name, status: contract.status,
      expires_at: contract.expires_at, otp_required: contract.otp_required?, otp_done: contract.otp_done?,
      otp_sent_at: contract.otp_sent_at, phone_end: contract.signer_phone.to_s.gsub(/\D/, '').last(4), signed_sha256: contract.signed_sha256
    }
  end
end
