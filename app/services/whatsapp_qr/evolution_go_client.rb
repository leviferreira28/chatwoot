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

  def send_text(number:, text:, quoted: nil)
    payload = { number: number, text: text, quoted: quote(quoted) }.compact
    request(:post, '/send/text', payload, key: token).dig('data', 'Info', 'ID')
  end

  # "digitando..." on the customer's WhatsApp, until the next message
  def send_typing(number:)
    request(:post, '/message/presence', { number: number, state: 'composing', isAudio: false }, key: token)
  end

  def send_contact(number:, full_name:, phone:)
    payload = { number: number, vcard: { fullName: full_name, phone: phone } }
    request(:post, '/send/contact', payload, key: token).dig('data', 'Info', 'ID')
  end

  def send_media(number:, media:, quoted: nil)
    payload = {
      number: number, url: media[:url], type: MEDIA_TYPES.fetch(media[:file_type].to_sym, 'document'), caption: media[:caption],
      filename: media[:filename], quoted: quote(quoted)
    }
    request(:post, '/send/media', payload.compact, key: token).dig('data', 'Info', 'ID')
  end

  # fromMe tells whose message it is: without it the engine looks for the customer's message
  # with that id, and a reaction to the agent's own message never shows
  def send_reaction(number:, message_id:, from_me:, emoji:)
    payload = { number: number, id: message_id, fromMe: from_me, reaction: emoji }
    request(:post, '/message/react', payload, key: token).dig('data', 'Info', 'ID')
  end

  # The engine answers with the picture itself, as base64
  def profile_picture_url(number:)
    avatar = request(:post, '/user/avatar', { number: number, preview: false }, key: token)['avatar'].presence
    avatar && "data:image/jpeg;base64,#{avatar}"
  end

  # The send answers only after WhatsApp's server acknowledged the message
  def send_confirmed?
    true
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

  def check_number(number)
    data = request(:post, '/user/check', { number: [number] }, key: token)['data']
    users = data.is_a?(Hash) ? data['Users'] : data
    user = Array(users).first
    user.is_a?(Hash) && user.key?('IsInWhatsapp') ? user['IsInWhatsapp'] == true : nil
  end

  def token
    connection.instance_token
  end

  def quote(quoted)
    quoted.present? ? { messageId: quoted[:id] } : nil
  end

  def parse_message(data)
    info = data['Info'] || {}
    return WhatsappQr::Event.ignored if info['IsGroup']

    message = {
      id: info['ID'], phone: WhatsappQr::Jid.first_phone(info.values_at('Chat', 'SenderAlt', 'RecipientAlt')),
      from_me: info['IsFromMe'] == true, push_name: info['PushName'], sent_at: sent_at(info['Timestamp'])
    }.merge(parse_message_content(data['Message'] || {}, id: info['ID']))
    WhatsappQr::Event.new(kind: :message, message: message)
  end
end
