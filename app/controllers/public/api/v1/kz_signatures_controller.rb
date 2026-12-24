# The customer's side of the KzSign (the page /assinar#<token>): the contract, the
# codes sent to their WhatsApp and/or e-mail, the photos (document, selfie), the signature and
# the refusal. The token is the only key and
# comes in the X-Signature-Token header, so it never shows in a URL or a log; each step goes
# to the contract's audit trail with its time, IP and device.
class Public::Api::V1::KzSignaturesController < PublicController
  MAX_SIGNATURE_BYTES = 500.kilobytes
  PNG_DATA_URL = %r{\Adata:image/png;base64,([A-Za-z0-9+/=]+)\z}

  before_action :fetch_request
  around_action :use_account_locale
  before_action :ensure_open, only: [:otp, :verify, :photo, :sign, :refuse]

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
    otp_service.deliver!(request)
    render json: present
  rescue KzSignature::Otp::Error => e
    render json: { error: e.message, code: e.code }, status: :unprocessable_entity
  end

  def verify
    otp_service.verify!(params[:code], request)
    render json: present
  rescue KzSignature::Otp::Error => e
    render json: { error: e.message, code: e.code }, status: :unprocessable_entity
  end

  def photo
    photos.store!(params[:kind].to_s, params[:image], request)
    render json: present
  rescue KzSignature::Photos::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  def document_type
    photos.choose_document!(params[:document_type].to_s, request)
    render json: present
  rescue KzSignature::Photos::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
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

  # The customer's messages (code, errors) and the team's notes in the account's language, not
  # the installation default
  def use_account_locale(&)
    I18n.with_locale(@signature_request.account.locale, &)
  end

  def photos
    @photos ||= KzSignature::Photos.new(@signature_request)
  end

  # The channel asked for, one of those the contract requires
  def otp_service
    channel = params[:channel].presence || 'whatsapp'
    raise ActionController::BadRequest, 'channel' unless @signature_request.code_channels.include?(channel)

    KzSignature::Otp.new(@signature_request, channel)
  end

  def ensure_open
    render json: { error: I18n.t('kz_signature.errors.closed') }, status: :unprocessable_entity unless @signature_request.open?
  end

  def first_visit_from_here?
    @signature_request.events.none? { |event| event['event'] == 'opened' && event['ip'] == request.remote_ip }
  end

  def sign_error
    return I18n.t('kz_signature.errors.otp_first') unless @signature_request.codes_done?
    return photos.sign_error if photos.sign_error
    return I18n.t('kz_signature.errors.consent') unless ActiveModel::Type::Boolean.new.cast(params[:accepted])
    return I18n.t('kz_signature.errors.signature') if signature_kind.nil?
    return I18n.t('kz_signature.errors.location') if @signature_request.location_required? && location.nil?

    nil
  end

  # The drawing or the typed name, whichever the contract allows (a typed name comes with its
  # picture in the chosen handwriting font)
  def signature_kind
    settings = @signature_request.settings
    return 'type' if settings['type'] && typed_name.present?
    return 'draw' if settings['draw'] && signature_png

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
    typed = signature_kind == 'type'
    @signature_request.signature_image.attach(io: StringIO.new(signature_png), filename: 'assinatura.png', content_type: 'image/png') if signature_png
    @signature_request.record_event!('consent', request)
    @signature_request.update!(status: 'signing', signed_at: Time.current)
    @signature_request.record_event!('signed', request, { 'typed_name' => (typed_name if typed), 'location' => location }.compact)
  end

  # Where the customer was, when the browser told it (required when the contract asks for it)
  def location
    lat = Float(params.dig(:location, :latitude), exception: false)
    lng = Float(params.dig(:location, :longitude), exception: false)
    return if lat.nil? || lng.nil? || lat.abs > 90 || lng.abs > 180

    { 'latitude' => lat.round(5), 'longitude' => lng.round(5), 'accuracy' => params.dig(:location, :accuracy).to_f.round }
  end

  def note(content)
    conversation = @signature_request.conversation
    conversation.messages.create!(account: conversation.account, inbox: conversation.inbox, message_type: :activity, content: content)
  end

  def present
    contract = @signature_request
    {
      name: contract.name, company: contract.account.name, signer_name: contract.signer_name, status: contract.status,
      expires_at: contract.expires_at, signed_sha256: contract.signed_sha256, codes: contract.code_channels.map { |channel| code_state(channel) },
      location_required: contract.location_required?, draw: contract.settings['draw'], type: contract.settings['type'],
      photos: photos_state
    }
  end

  def photos_state
    settings = @signature_request.settings
    { required: photos.required, taken: photos.taken, upload: settings['document_upload'], document: settings['document_photo'],
      document_type: photos.document_type, document_types: photos.document_types,
      ai_check: ai_check?, identity: identity_state }
  end

  # Whether the AI check holds the signature now: none, checking, ok, mismatch or locked
  def identity_state
    KzSignature::IdentityGate.new(@signature_request).state
  end

  # The photos go to the AI identity check (the page tells the customer so)
  def ai_check?
    settings = @signature_request.settings
    (settings['document_photo'] && settings['ai_check'] && @signature_request.account.kz_signature_setting&.ai_credential.present?) || false
  end

  # Where each code goes, shown only in part
  def code_state(channel)
    contract = @signature_request
    to = channel == 'email' ? masked_email(contract.signer_email) : contract.signer_phone.to_s.gsub(/\D/, '').last(4)
    { channel: channel, to: to, done: contract.code_done?(channel),
      sent_at: contract.public_send(KzSignature::Otp.column(channel, :sent_at)) }
  end

  def masked_email(email)
    user, domain = email.to_s.split('@', 2)
    "#{user.to_s.first(2)}***@#{domain}"
  end
end
