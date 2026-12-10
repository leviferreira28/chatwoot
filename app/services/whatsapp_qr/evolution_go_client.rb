# Evolution Go (whatsmeow). Creating, listing and deleting instances takes the server key;
# everything else takes the instance token.
class WhatsappQr::EvolutionGoClient < WhatsappQr::Client
  EVENTS = %w[MESSAGE CONNECTION].freeze
  CONNECTED_EVENTS = %w[Connected PairSuccess].freeze
  DISCONNECTED_EVENTS = %w[LoggedOut Disconnected ConnectFailure TemporaryBan].freeze
  MEDIA_TYPES = { image: 'image', video: 'video', audio: 'audio' }.freeze

  def create_instance
    response = request(:post, '/instance/create', { name: connection.instance_name, token: connection.instance_token }, key: server_key)
    response.dig('data', 'id')
  end

  def delete_instance
    request(:delete, "/instance/delete/#{connection.instance_id}", key: server_key)
  end

  def instance_count
    Array(request(:get, '/instance/all', key: server_key)['data']).size
  end

  def connect(webhook_url:)
    request(:post, '/instance/connect', { webhookUrl: webhook_url, subscribe: EVENTS, immediate: true }, key: token)
  end

  def logged_in?
    request(:get, '/instance/status', key: token).dig('data', 'LoggedIn') == true
  end

  # Evolution Go needs a moment to produce the first code; until then there is none
  def qr_code
    request(:get, '/instance/qr', key: token).dig('data', 'qrcode').presence
  rescue WhatsappQr::Error
    nil
  end

  def logout
    request(:delete, '/instance/logout', key: token)
  end

  def send_text(number:, text:)
    request(:post, '/send/text', { number: number, text: text }, key: token).dig('data', 'Info', 'ID')
  end

  def send_media(number:, url:, file_type:, caption: nil, filename: nil)
    payload = { number: number, url: url, type: MEDIA_TYPES.fetch(file_type.to_sym, 'document'), caption: caption, filename: filename }
    request(:post, '/send/media', payload.compact, key: token).dig('data', 'Info', 'ID')
  end

  def parse_event(payload)
    event = payload['event']
    data = payload['data'] || {}
    return parse_message(data) if event == 'Message'
    return WhatsappQr::Event.new(kind: :connected, phone_number: WhatsappQr::Jid.phone(data['ID'])) if CONNECTED_EVENTS.include?(event)
    return WhatsappQr::Event.new(kind: :disconnected) if DISCONNECTED_EVENTS.include?(event)

    WhatsappQr::Event.ignored
  end

  private

  def token
    connection.instance_token
  end

  def parse_message(data)
    info = data['Info'] || {}
    return WhatsappQr::Event.ignored if info['IsGroup']

    message = {
      id: info['ID'], phone: WhatsappQr::Jid.first_phone(info.values_at('Chat', 'SenderAlt', 'RecipientAlt')),
      from_me: info['IsFromMe'] == true, push_name: info['PushName']
    }.merge(parse_message_content(data['Message'] || {}, id: info['ID']))
    WhatsappQr::Event.new(kind: :message, message: message)
  end
end
