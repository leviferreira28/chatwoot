# Calls the HubSoft integration API of one account. The OAuth token lasts 30 days and the
# token route allows only 30 requests per minute, so it is cached and renewed once when
# HubSoft answers 401.
class Hubsoft::Client
  class Error < StandardError; end
  # HubSoft answers 200 with status "error" when a search finds nothing
  class EmptyResult < Error; end
  # 422: HubSoft validated the data and refused it, so nothing was saved
  class Rejected < Error; end

  TIMEOUT_SECONDS = 15
  INVOICE_LIMIT = 12
  TOKEN_SAFETY_MARGIN = 1.hour

  def initialize(setting)
    @setting = setting
  end

  def get(path, query = {})
    request(:get, path, { query: query })
  end

  # wait_seconds: a longer wait for slow routes run in jobs (the CPE restart)
  def post(path, body = {}, wait_seconds = TIMEOUT_SECONDS)
    request(:post, path, { body: body.to_json, timeout: wait_seconds })
  end

  def put(path, body = {})
    request(:put, path, { body: body.to_json })
  end

  # Unpaid invoices of one service, newest HubSoft order
  def open_invoices(service_id)
    Array(get('cliente/financeiro', busca: 'id_cliente_servico', termo_busca: service_id.to_i, apenas_pendente: 'sim',
                                    limit: INVOICE_LIMIT)['faturas'])
  end

  def fetch_token!
    Rails.cache.delete(token_cache_key)
    token
  end

  private

  attr_reader :setting

  def request(method, path, options, retried: false)
    response = HTTParty.public_send(
      method, "#{setting.api_url}/api/v1/integracao/#{path}",
      { timeout: TIMEOUT_SECONDS }.merge(options, headers: { 'Authorization' => "Bearer #{token}", 'Content-Type' => 'application/json' })
    )
    if response.code == 401 && !retried
      Rails.cache.delete(token_cache_key)
      return request(method, path, options, retried: true)
    end

    parse(response)
  rescue HTTParty::Error, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => e
    raise Error, I18n.t('hubsoft.errors.unreachable', error: e.message.truncate(150))
  end

  def parse(response)
    body = parsed_body(response)
    return body if response.success? && body['status'] != 'error'
    raise EmptyResult, error_text(body) if response.success?
    raise Rejected, error_text(body).presence || I18n.t('hubsoft.errors.http', code: response.code) if response.code == 422

    raise Error, error_text(body).presence || I18n.t('hubsoft.errors.http', code: response.code)
  end

  # HubSoft's message with the fields it points out, under whatever key it uses for them
  # ({ "errors": { "campo": ["motivo"] } }, "erros", "validacao"...)
  def error_text(body)
    message = body['msg'].presence || body['message'].to_s
    details = body.except('status', 'msg', 'message').values.select { |value| value.is_a?(Hash) || value.is_a?(Array) }
    [message, details.flat_map { |detail| reasons_of(detail) }.join('; ').presence].compact_blank.join(' → ').truncate(400)
  end

  def reasons_of(detail)
    return detail.map { |item| item.is_a?(String) ? item : item.to_json } if detail.is_a?(Array)

    detail.map { |field, reasons| "#{field}: #{Array(reasons).join(', ')}" }
  end

  # Some routes (the CPE restart) answer with a body that is not JSON
  def parsed_body(response)
    body = response.parsed_response
    body.is_a?(Hash) ? body : {}
  rescue JSON::ParserError
    Rails.logger.info "[HubSoft] #{response.request.path} answered #{response.code} without JSON: #{response.body.to_s.truncate(300)}"
    {}
  end

  def token
    Rails.cache.read(token_cache_key) || request_token
  end

  def request_token
    response = HTTParty.post(
      "#{setting.api_url}/oauth/token",
      body: credentials.to_json, headers: { 'Content-Type' => 'application/json' }, timeout: TIMEOUT_SECONDS
    )
    raise Error, I18n.t('hubsoft.errors.login', error: response.parsed_response.try(:[], 'message') || response.code) unless response.success?

    Rails.cache.write(token_cache_key, response['access_token'], expires_in: response['expires_in'].to_i.seconds - TOKEN_SAFETY_MARGIN)
    response['access_token']
  end

  def credentials
    { client_id: setting.client_id, client_secret: setting.client_secret, username: setting.username, password: setting.password,
      grant_type: 'password' }
  end

  # Saving new credentials changes updated_at and drops the old token
  def token_cache_key
    "hubsoft_token:#{setting.account_id}:#{setting.updated_at.to_i}"
  end
end
