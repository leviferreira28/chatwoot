# Calls the Evolution Go server that keeps the unofficial WhatsApp sessions (see
# EvolutionGoSetting). Creating, listing and deleting instances takes the server key;
# everything else takes the token of the instance.
class EvolutionGo::Client
  class Error < StandardError; end

  TIMEOUT_SECONDS = 30
  MEDIA_TYPES = { 'image' => 'image', 'video' => 'video', 'audio' => 'audio' }.freeze

  def initialize(token: nil)
    @token = token
  end

  def create_instance(name:, token:)
    request(:post, '/instance/create', { name: name, token: token }, key: server_key)
  end

  def list_instances
    request(:get, '/instance/all', nil, key: server_key)
  end

  def delete_instance(instance_id)
    request(:delete, "/instance/delete/#{instance_id}", nil, key: server_key)
  end

  def connect(webhook_url:, events:)
    request(:post, '/instance/connect', { webhookUrl: webhook_url, subscribe: events, immediate: true })
  end

  def qr_code
    request(:get, '/instance/qr')
  end

  def status
    request(:get, '/instance/status')
  end

  def logout
    request(:delete, '/instance/logout')
  end

  # Returns the WhatsApp message id
  def send_text(number:, text:)
    response = request(:post, '/send/text', { number: number, text: text })
    response.dig('data', 'Info', 'ID')
  end

  def send_media(number:, url:, file_type:, caption: nil, filename: nil)
    payload = { number: number, url: url, type: MEDIA_TYPES.fetch(file_type, 'document'), caption: caption, filename: filename }.compact
    response = request(:post, '/send/media', payload)
    response.dig('data', 'Info', 'ID')
  end

  private

  def request(method, path, body = nil, key: @token)
    response = HTTParty.public_send(
      method, "#{base_url}#{path}",
      headers: { 'apikey' => key, 'Content-Type' => 'application/json' }, body: body&.to_json, timeout: TIMEOUT_SECONDS
    )
    parse(response)
  rescue HTTParty::Error, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => e
    raise Error, I18n.t('evolution_go.errors.unreachable', error: e.message.truncate(150))
  end

  def parse(response)
    body = response.parsed_response
    body = {} unless body.is_a?(Hash)
    return body if response.success?

    raise Error, body['error'].presence || I18n.t('evolution_go.errors.http', code: response.code)
  end

  def base_url
    required(EvolutionGoSetting.base_url).delete_suffix('/')
  end

  def server_key
    required(EvolutionGoSetting.api_key)
  end

  def required(value)
    value.presence || raise(Error, I18n.t('evolution_go.errors.not_configured'))
  end
end
