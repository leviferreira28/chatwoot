# Common ground of the engine clients: HTTP with the engine's server address, error
# handling and the WhatsApp message keys both engines share (Baileys and whatsmeow use
# the same protobuf names). Each engine client implements:
#   create_instance -> instance id, delete_instance, connect(webhook_url:), logged_in?,
#   qr_code -> image data URL or nil, logout, send_text(number:, text:) -> message id,
#   send_media(number:, media: { url:, file_type:, caption:, filename: }) -> message id,
#   send_reaction(number:, message_id:, from_me:, emoji:), profile_picture_url(number:) -> URL or data URL,
#   parse_event(payload) -> WhatsappQr::Event; and, per server, instance_count. Text and media
#   take quoted: { id:, from_me: } to reply to a message. Only Zapo links with a pairing code.
#   Engines with a vCard call add send_contact(number:, full_name:, phone:); the others send the card as text.
#   send_confirmed? says whether a send returns only after WhatsApp's server acknowledged the
#   message (whatsmeow and zapo wait for that ack); Evolution API answers before it and reports
#   the ack later as a :receipt event.
class WhatsappQr::Client
  TIMEOUT_SECONDS = 30
  MEDIA_MESSAGES = {
    'imageMessage' => :image, 'stickerMessage' => :image, 'videoMessage' => :video,
    'audioMessage' => :audio, 'documentMessage' => :file
  }.freeze

  def self.for(connection)
    client_class(connection.provider).new(connection)
  end

  def self.client_class(provider)
    {
      'evolution_go' => WhatsappQr::EvolutionGoClient, 'evolution_api' => WhatsappQr::EvolutionApiClient,
      'zapo' => WhatsappQr::ZapoClient
    }.fetch(provider)
  end

  def send_confirmed?
    false
  end

  # Number of instances on the provider's server, which proves its address and key
  def self.instance_count(provider)
    client_class(provider).new(nil, provider: provider).instance_count
  end

  attr_reader :connection

  # Evolution Go has no documented route to delete a sent message for everyone
  def revoke(**)
    raise WhatsappQr::Error, I18n.t('whatsapp_qr.errors.revoke_unsupported')
  end

  def pairing_code(**)
    raise WhatsappQr::Error, I18n.t('whatsapp_qr.errors.pairing_unsupported')
  end

  # An inactive inbox pauses its session without logging out, so reactivating needs no QR code.
  # Zapo closes the connection keeping the keys; Evolution Go and Evolution API have no such
  # route (their logout erases the session), so the session stays open and KzChat ignores its
  # events while paused (WhatsappQr::WebhookEventJob).
  def can_pause?
    true
  end

  def pause; end

  def resume; end

  # Whether the number has a WhatsApp account: true, false, or nil when the engine can't
  # tell (no such query, session down, no verdict), which never blocks the agent
  def on_whatsapp?(number:)
    check_number(number)
  rescue WhatsappQr::Error
    nil
  end

  def initialize(connection, provider: connection&.provider)
    @connection = connection
    @provider = provider
  end

  private

  def check_number(_number)
    nil
  end

  def request(method, path, body = nil, key:)
    response = HTTParty.public_send(
      method, "#{base_url}#{path}",
      headers: { 'apikey' => key, 'Content-Type' => 'application/json' }, body: body&.to_json, timeout: TIMEOUT_SECONDS
    )
    parse_response(response)
  rescue HTTParty::Error, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => e
    raise WhatsappQr::Error, I18n.t('whatsapp_qr.errors.unreachable', error: e.message.truncate(150))
  end

  def parse_response(response)
    body = response.parsed_response
    return body if response.success?

    raise WhatsappQr::Error, error_message(body).presence || I18n.t('whatsapp_qr.errors.http', code: response.code)
  end

  def error_message(body)
    return unless body.is_a?(Hash)

    Array(body.dig('response', 'message')).join(', ').presence || body['error'].presence || body['message'].presence
  end

  def base_url
    required(WhatsappQrServer.base_url(@provider)).delete_suffix('/')
  end

  def server_key
    required(WhatsappQrServer.api_key(@provider))
  end

  def required(value)
    value.presence || raise(WhatsappQr::Error, I18n.t('whatsapp_qr.errors.not_configured'))
  end

  # "Delete for everyone" arrives as a protocol message naming the deleted one
  def revoked_event(message)
    protocol = message.to_h['protocolMessage'] || {}
    return unless ['REVOKE', 0].include?(protocol['type']) && protocol.dig('key', 'id').present?

    WhatsappQr::Event.new(kind: :revoked, message: { id: protocol.dig('key', 'id') })
  end

  # When WhatsApp says the message was sent: seconds (Evolution API, Zapo; Baileys may wrap
  # them as { low: }) or a time string (Evolution Go). Nil when the engine doesn't say.
  def sent_at(value)
    value = value['low'] if value.is_a?(Hash)
    return Time.zone.at(value.to_i) if value.to_s.match?(/\A\d+\z/)

    Time.zone.parse(value.to_s) if value.present?
  rescue ArgumentError
    nil
  end

  # Text and media of a WhatsApp message as both engines send it; the file itself comes
  # inline (base64) or as a link, depending on the engine's storage
  def parse_message_content(message, id:)
    media_key = MEDIA_MESSAGES.keys.find { |key| message[key].present? }
    media = message[media_key] || {}
    text = message['conversation'].presence || message.dig('extendedTextMessage', 'text').presence || media['caption'].presence
    { text: text, media: media_key && parsed_media(message, media, MEDIA_MESSAGES[media_key], id), reaction: parsed_reaction(message),
      location: parsed_location(message) }
  end

  # A location the customer sent: the current one or, if they shared it in real time, its
  # first point (later updates of a live location are not followed)
  def parsed_location(message)
    location = message['locationMessage'] || message['liveLocationMessage']
    return if location.blank? || location['degreesLatitude'].blank? || location['degreesLongitude'].blank?

    { latitude: location['degreesLatitude'], longitude: location['degreesLongitude'], name: location['name'].presence,
      address: location['address'].presence }
  end

  # A customer's reaction: the emoji (empty when they take it back) and the message it points
  # at. Evolution API (Baileys) names the key's id "id"; Evolution Go (whatsmeow) "ID".
  def parsed_reaction(message)
    reaction = message['reactionMessage']
    return if reaction.blank?

    key = reaction['key'] || {}
    { emoji: reaction['text'].to_s, target_id: key['id'].presence || key['ID'] }
  end

  def parsed_media(message, media, file_type, id)
    mime_type = (media['mimetype'].presence || message['mimetype'].presence || 'application/octet-stream').split(';').first
    {
      file_type: file_type, base64: message['base64'].presence, url: message['mediaUrl'].presence, mime_type: mime_type,
      filename: media['fileName'].presence || "#{id}#{Rack::Mime::MIME_TYPES.invert[mime_type]}"
    }
  end
end
