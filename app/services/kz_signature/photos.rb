# The photos a contract asks the signer for: the identity document with a photo and a selfie
# from the camera. The signer first says which document they have, and only its sides are
# asked for: the CNH and the new RG (CIN) have everything on the front, the old RG has the name
# and CPF on the back, and the digital CNH is a file (PDF or picture) from the phone. The page
# sends each photo as a JPEG or PNG, or the document as a PDF when the model allows files from
# the phone; it is kept with the contract as sent and goes to the signatures report marked
# CONFIDENCIAL with when it was sent; its sending goes to the audit trail. Signing waits for
# all of them.
class KzSignature::Photos
  class Error < StandardError; end

  DOCUMENT_KINDS = %w[document_front document_back].freeze
  KINDS = (DOCUMENT_KINDS + %w[selfie]).freeze
  DOCUMENT_TYPES = {
    'cnh' => %w[document_front], 'cin' => %w[document_front], 'rg' => DOCUMENT_KINDS, 'digital' => %w[document_front]
  }.freeze
  MAX_BYTES = 8.megabytes
  SIGNATURES = { 'image/jpeg' => "\xFF\xD8\xFF".b, 'image/png' => "\x89PNG".b }.freeze
  PDF = { 'application/pdf' => '%PDF'.b }.freeze

  pattr_initialize :request

  # The documents the signer can choose: the digital CNH only when files from the phone are allowed
  def document_types
    request.settings['document_upload'] ? DOCUMENT_TYPES.keys : DOCUMENT_TYPES.keys - %w[digital]
  end

  # The one chosen; a contract whose photos came before the choice existed counts by its sides
  def document_type
    request.document_type.presence || (request.document_back.attached? ? 'rg' : nil)
  end

  # The photos this contract needs, in the order the page asks for them
  def required
    settings = request.settings
    documents = settings['document_photo'] ? DOCUMENT_TYPES.fetch(document_type.to_s, %w[document_front]) : []
    documents + (settings['selfie'] ? %w[selfie] : [])
  end

  # After a mismatch that holds the signature, a photo the AI refused counts again only once
  # it is taken anew (or the team approves the identity)
  def taken
    required.select { |kind| request.public_send(kind).attached? && !refused?(kind) }
  end

  def complete?
    taken.size == required.size && (document_type.present? || !request.settings['document_photo'])
  end

  # Changing the document drops the sides the new one doesn't have
  def choose_document!(type, http_request)
    raise Error, I18n.t('kz_signature.errors.document_type') unless request.settings['document_photo'] && document_types.include?(type)

    request.update!(document_type: type)
    (DOCUMENT_KINDS - required).each { |kind| request.public_send(kind).purge }
    request.record_event!("document_#{type}", http_request)
    check_identity_later
  end

  # The photos for the report, marked by kzsign (a PDF by its first page): { kind => { image:, at: } }
  def marked(client = KzSignature::Client.new)
    KINDS.select { |kind| request.public_send(kind).attached? }.index_with do |kind|
      at = sent_at(kind)
      lines = [I18n.t('kz_signature.audit.confidential'), at&.strftime('%d/%m/%Y %H:%M:%S')].compact
      { image: client.watermark(request.public_send(kind).blob.open(&:read), lines), at: at }
    end
  end

  # file: the uploaded photo, or the document's PDF (checked by kzsign, which must be able to open it)
  def store!(kind, file, http_request)
    raise Error, I18n.t('kz_signature.errors.photo_kind') unless asks_for?(kind)
    raise Error, I18n.t('kz_signature.errors.identity_locked') if KzSignature::IdentityGate.new(request).locked?

    data = file.respond_to?(:read) ? file.read : ''
    type = file_type(kind, data)
    raise Error, I18n.t('kz_signature.errors.photo_file') unless type

    request.public_send(kind).attach(io: StringIO.new(data), filename: "#{kind}.#{type.split('/').last}", content_type: type)
    request.record_event!("photo_#{kind}", http_request)
    check_identity_later
  end

  # Why the customer can't sign yet because of the photos, or nil
  def sign_error
    return I18n.t('kz_signature.errors.photos') unless complete?

    gate = KzSignature::IdentityGate.new(request)
    return unless gate.holding?

    I18n.t(gate.locked? ? 'kz_signature.errors.identity_locked' : 'kz_signature.errors.identity')
  end

  # The photos sent, as one value that changes when any of them is taken again
  def fingerprint
    taken.map { |kind| request.public_send(kind).blob.checksum }.join(',')
  end

  private

  # The AI identity check, once all the photos are in (a photo taken again checks again); it
  # waits a moment so a photo retaken right away is checked only once
  def check_identity_later
    return unless complete? && request.settings['ai_check'] && request.document_front.attached?

    # The page waits for the result when the check can hold the signature
    wait = KzSignature::IdentityGate.new(request).required? ? 0 : KzSignature::IdentityCheck::WAIT
    KzSignature::IdentityCheckJob.set(wait: wait).perform_later(request.id)
  end

  def refused?(kind)
    check = request.identity_check
    check['retake'] && check['refused'].to_h[kind] == request.public_send(kind).blob.id
  end

  def asks_for?(kind)
    required.include?(kind) && (kind == 'selfie' || document_type.present?)
  end

  # The file's type when it is one this photo takes, or nil (a PDF with a password or broken is refused)
  def file_type(kind, data)
    return if data.bytesize > MAX_BYTES

    type = accepted(kind).find { |_type, start| data.start_with?(start) }&.first
    return type unless type == 'application/pdf'

    readable_pdf?(data) ? type : nil
  end

  def readable_pdf?(data)
    KzSignature::Client.new.page_image(data)
    true
  rescue KzSignature::Client::Error
    false
  end

  def accepted(kind)
    DOCUMENT_KINDS.include?(kind) && request.settings['document_upload'] ? SIGNATURES.merge(PDF) : SIGNATURES
  end

  def sent_at(kind)
    event = request.events.reverse.find { |item| item['event'] == "photo_#{kind}" }
    event && Time.zone.parse(event['at'].to_s).in_time_zone(KzSignature::AuditPage::TIME_ZONE)
  end
end
