# zapo-js through the KzNet gateway (deploy/kznet/zapo-gateway). Every call takes the
# server key; the gateway already sends events in the shape of WhatsappQr::Event.
class WhatsappQr::ZapoClient < WhatsappQr::Client
  def create_instance
    request(:post, '/instances', { name: connection.instance_name }, key: server_key)['id']
  end

  def delete_instance
    request(:delete, instance_path, key: server_key)
  end

  def instance_count
    Array(request(:get, '/instances', key: server_key)['instances']).size
  end

  def connect(webhook_url:)
    request(:post, "#{instance_path}/connect", { webhook_url: webhook_url }, key: server_key)
  end

  def logged_in?
    state['status'] == 'open'
  end

  def qr_code
    state['qr'].presence
  end

  def logout
    request(:post, "#{instance_path}/logout", key: server_key)
  end

  def pause
    request(:post, "#{instance_path}/pause", key: server_key)
  end

  def resume
    request(:post, "#{instance_path}/resume", key: server_key)
  end

  def send_text(number:, text:, quoted: nil)
    request(:post, "#{instance_path}/send/text", { number: number, text: text, quoted: quoted }.compact, key: server_key)['id']
  end

  def send_media(number:, media:, quoted: nil)
    payload = {
      number: number, url: media[:url], file_type: media[:file_type].to_s, caption: media[:caption], filename: media[:filename], quoted: quoted
    }
    request(:post, "#{instance_path}/send/media", payload.compact, key: server_key)['id']
  end

  def send_reaction(number:, message_id:, from_me:, emoji:)
    payload = { number: number, message_id: message_id, from_me: from_me, emoji: emoji }
    request(:post, "#{instance_path}/send/reaction", payload, key: server_key)['id']
  end

  def revoke(number:, message_id:)
    request(:post, "#{instance_path}/send/revoke", { number: number, message_id: message_id }, key: server_key)
  end

  def profile_picture_url(number:)
    request(:get, "#{instance_path}/profile-picture?number=#{number}", key: server_key)['url'].presence
  end

  # Eight-letter code the user types in WhatsApp > Linked devices > Link with phone number
  def pairing_code(phone:)
    request(:post, "#{instance_path}/pairing-code", { phone: phone }, key: server_key)['code']
  end

  # The send answers only after WhatsApp's server acknowledged the message
  def send_confirmed?
    true
  end

  def parse_event(payload)
    data = payload['data'] || {}
    case payload['event']
    when 'message' then WhatsappQr::Event.new(kind: :message, message: parse_message(data))
    when 'connected' then WhatsappQr::Event.new(kind: :connected, phone_number: data['phone'])
    when 'disconnected' then WhatsappQr::Event.new(kind: :disconnected)
    when 'revoked' then WhatsappQr::Event.new(kind: :revoked, message: { id: data['id'] })
    else WhatsappQr::Event.ignored
    end
  end

  private

  # The gateway asks WhatsApp (usync); exists is null when the server gave no verdict
  def check_number(number)
    request(:post, "#{instance_path}/check-number", { number: number }, key: server_key)['exists']
  end

  def instance_path
    "/instances/#{connection.instance_id}"
  end

  def state
    request(:get, "#{instance_path}/state", key: server_key)
  end

  def parse_message(data)
    media = data['media']
    reaction = data['reaction']
    {
      id: data['id'], phone: data['phone'], from_me: data['from_me'] == true, push_name: data['push_name'], text: data['text'],
      sent_at: sent_at(data['sent_at']),
      media: media && {
        file_type: media['file_type'].to_sym, base64: media['base64'], url: nil,
        mime_type: media['mime_type'], filename: media['filename']
      },
      reaction: reaction && { emoji: reaction['emoji'].to_s, target_id: reaction['target_id'] },
      location: parsed_zapo_location(data['location'])
    }
  end

  # The current location or the first point of a real-time one (the gateway's locationOf)
  def parsed_zapo_location(location)
    return if location.blank? || location['latitude'].nil? || location['longitude'].nil?

    { latitude: location['latitude'], longitude: location['longitude'], name: location['name'].presence, address: location['address'].presence }
  end
end
