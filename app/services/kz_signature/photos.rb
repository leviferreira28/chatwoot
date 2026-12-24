# The photos a contract asks the signer for: the identity document with a photo (front and
# back, from the camera or, when the model allows, from the phone's gallery) and a selfie from
# the camera. The page sends each one as a JPEG or PNG; it is kept with the contract as sent and
# goes to the signatures report marked CONFIDENCIAL with when it was sent; its sending goes to
# the audit trail. Signing waits for all of them.
class KzSignature::Photos
  class Error < StandardError; end

  DOCUMENT_KINDS = %w[document_front document_back].freeze
  KINDS = (DOCUMENT_KINDS + %w[selfie]).freeze
  MAX_BYTES = 8.megabytes
  SIGNATURES = { 'image/jpeg' => "\xFF\xD8\xFF".b, 'image/png' => "\x89PNG".b }.freeze

  pattr_initialize :request

  # The photos this contract needs, in the order the page asks for them
  def required
    settings = request.settings
    (settings['document_photo'] ? DOCUMENT_KINDS : []) + (settings['selfie'] ? %w[selfie] : [])
  end

  def taken
    required.select { |kind| request.public_send(kind).attached? }
  end

  def complete?
    taken.size == required.size
  end

  # The photos for the report, marked by kzsign: { kind => { image:, at: } }, in KINDS order
  def marked(client = KzSignature::Client.new)
    KINDS.select { |kind| request.public_send(kind).attached? }.index_with do |kind|
      at = sent_at(kind)
      lines = [I18n.t('kz_signature.audit.confidential'), at&.strftime('%d/%m/%Y %H:%M:%S')].compact
      { image: client.watermark(request.public_send(kind).blob.open(&:read), lines), at: at }
    end
  end

  # file: the uploaded photo
  def store!(kind, file, http_request)
    raise Error, I18n.t('kz_signature.errors.photo_kind') unless required.include?(kind)

    data = file.respond_to?(:read) ? file.read : ''
    type = SIGNATURES.find { |_type, start| data.start_with?(start) }&.first
    raise Error, I18n.t('kz_signature.errors.photo_file') if type.nil? || data.bytesize > MAX_BYTES

    request.public_send(kind).attach(io: StringIO.new(data), filename: "#{kind}.#{type.split('/').last}", content_type: type)
    request.record_event!("photo_#{kind}", http_request)
  end

  private

  def sent_at(kind)
    event = request.events.reverse.find { |item| item['event'] == "photo_#{kind}" }
    event && Time.zone.parse(event['at'].to_s).in_time_zone(KzSignature::AuditPage::TIME_ZONE)
  end
end
