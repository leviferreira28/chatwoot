# Evolution API v2 (Baileys). Instances are addressed by name; every call takes the
# server key. Media in the webhook comes inline (base64).
class WhatsappQr::EvolutionApiClient < WhatsappQr::Client
  EVENTS = %w[MESSAGES_UPSERT MESSAGES_UPDATE CONNECTION_UPDATE].freeze
  # Statuses of messages.update that prove WhatsApp's server has the message
  CONFIRMED_STATUSES = %w[SERVER_ACK DELIVERY_ACK READ PLAYED].freeze
  MEDIA_TYPES = { image: 'image', video: 'video', audio: 'audio' }.freeze

  def create_instance
    response = request(:post, '/instance/create', {
                         instanceName: connection.instance_name, token: connection.instance_token,
                         integration: 'WHATSAPP-BAILEYS', qrcode: false, groupsIgnore: true
                       }, key: server_key)
    response.dig('instance', 'instanceId')
  end

  def delete_instance
    request(:delete, "/instance/delete/#{name}", key: server_key)
  end

  def instance_count
    Array(request(:get, '/instance/fetchInstances', key: server_key)).size
  end

  def connect(webhook_url:)
    request(:post, "/webhook/set/#{name}", {
              webhook: { enabled: true, url: webhook_url, byEvents: false, base64: true, events: EVENTS }
            }, key: server_key)
    request(:get, "/instance/connect/#{name}", key: server_key)
  end

  def logged_in?
    request(:get, "/instance/connectionState/#{name}", key: server_key).dig('instance', 'state') == 'open'
  end

  def qr_code
    request(:get, "/instance/connect/#{name}", key: server_key)['base64'].presence
  rescue WhatsappQr::Error
    nil
  end

  def logout
    request(:delete, "/instance/logout/#{name}", key: server_key)
  end

  def send_text(number:, text:, quoted: nil)
    payload = { number: number, text: text, quoted: quote(number, quoted) }.compact
    request(:post, "/message/sendText/#{name}", payload, key: server_key).dig('key', 'id')
  end

  # Voice notes have their own route; the rest go as media of their type
  def send_media(number:, media:, quoted: nil)
    if media[:file_type].to_sym == :audio
      payload = { number: number, audio: media[:url], quoted: quote(number, quoted) }.compact
      return request(:post, "/message/sendWhatsAppAudio/#{name}", payload, key: server_key).dig('key', 'id')
    end

    payload = {
      number: number, media: media[:url], mediatype: MEDIA_TYPES.fetch(media[:file_type].to_sym, 'document'), caption: media[:caption],
      fileName: media[:filename], quoted: quote(number, quoted)
    }
    request(:post, "/message/sendMedia/#{name}", payload.compact, key: server_key).dig('key', 'id')
  end

  def send_reaction(number:, message_id:, from_me:, emoji:)
    payload = { key: { remoteJid: WhatsappQr::Jid.from_phone(number), fromMe: from_me, id: message_id }, reaction: emoji }
    request(:post, "/message/sendReaction/#{name}", payload, key: server_key).dig('key', 'id')
  end

  def send_contact(number:, full_name:, phone:)
    payload = { number: number, contact: [{ fullName: full_name, wuid: phone, phoneNumber: "+#{phone}" }] }
    request(:post, "/message/sendContact/#{name}", payload, key: server_key).dig('key', 'id')
  end

  def revoke(number:, message_id:)
    request(:delete, "/chat/deleteMessageForEveryone/#{name}",
            { id: message_id, remoteJid: WhatsappQr::Jid.from_phone(number), fromMe: true }, key: server_key)
  end

  def profile_picture_url(number:)
    request(:post, "/chat/fetchProfilePictureUrl/#{name}", { number: number }, key: server_key)['profilePictureUrl'].presence
  end

  def parse_event(payload)
    data = payload['data'] || {}
    case payload['event']
    when 'messages.upsert' then parse_message(data)
    when 'messages.update' then parse_receipt(payload['data'])
    when 'connection.update' then parse_connection(data)
    else WhatsappQr::Event.ignored
    end
  end

  private

  def check_number(number)
    result = Array(request(:post, "/chat/whatsappNumbers/#{name}", { numbers: [number] }, key: server_key)).first
    result.is_a?(Hash) && result.key?('exists') ? result['exists'] == true : nil
  end

  def name
    connection.instance_name
  end

  def quote(number, quoted)
    return if quoted.blank?

    { key: { id: quoted[:id], fromMe: quoted[:from_me], remoteJid: WhatsappQr::Jid.from_phone(number) } }
  end

  def parse_message(data)
    key = data['key'] || {}
    return WhatsappQr::Event.ignored if key['remoteJid'].to_s.end_with?('@g.us')

    revoked = revoked_event(data['message'])
    return revoked if revoked

    message = {
      id: key['id'], phone: WhatsappQr::Jid.first_phone(key.values_at('remoteJid', 'remoteJidAlt', 'senderPn')),
      from_me: key['fromMe'] == true, push_name: data['pushName'], sent_at: sent_at(data['messageTimestamp'])
    }.merge(parse_message_content(data['message'] || {}, id: key['id']))
    WhatsappQr::Event.new(kind: :message, message: message)
  end

  # A status of messages we sent (one update or a list of them)
  def parse_receipt(data)
    updates = Array.wrap(data).select { |update| update.is_a?(Hash) && update['fromMe'] == true }
    ids = updates.select { |update| CONFIRMED_STATUSES.include?(update['status'].to_s) }.filter_map { |update| update['keyId'] }
    ids.any? ? WhatsappQr::Event.new(kind: :receipt, message: { ids: ids }) : WhatsappQr::Event.ignored
  end

  def parse_connection(data)
    case data['state']
    when 'open' then WhatsappQr::Event.new(kind: :connected, phone_number: WhatsappQr::Jid.phone(data['wuid']))
    when 'close' then WhatsappQr::Event.new(kind: :disconnected)
    else WhatsappQr::Event.ignored
    end
  end
end
