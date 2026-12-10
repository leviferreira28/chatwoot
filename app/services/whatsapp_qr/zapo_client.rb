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

  def send_text(number:, text:)
    request(:post, "#{instance_path}/send/text", { number: number, text: text }, key: server_key)['id']
  end

  def send_media(number:, url:, file_type:, caption: nil, filename: nil)
    payload = { number: number, url: url, file_type: file_type.to_s, caption: caption, filename: filename }
    request(:post, "#{instance_path}/send/media", payload.compact, key: server_key)['id']
  end

  def parse_event(payload)
    data = payload['data'] || {}
    case payload['event']
    when 'message' then WhatsappQr::Event.new(kind: :message, message: parse_message(data))
    when 'connected' then WhatsappQr::Event.new(kind: :connected, phone_number: data['phone'])
    when 'disconnected' then WhatsappQr::Event.new(kind: :disconnected)
    else WhatsappQr::Event.ignored
    end
  end

  private

  def instance_path
    "/instances/#{connection.instance_id}"
  end

  def state
    request(:get, "#{instance_path}/state", key: server_key)
  end

  def parse_message(data)
    media = data['media']
    {
      id: data['id'], phone: data['phone'], from_me: data['from_me'] == true, push_name: data['push_name'], text: data['text'],
      media: media && {
        file_type: media['file_type'].to_sym, base64: media['base64'], url: nil,
        mime_type: media['mime_type'], filename: media['filename']
      }
    }
  end
end
