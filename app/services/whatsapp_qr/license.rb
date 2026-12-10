# License of an engine server. Recent Evolution engines refuse to work ("service not
# activated") until they are activated, for free, on the Evolution Foundation licensing
# server. Their /license routes are public, so no key is sent. Older engines without the
# routes need no activation.
class WhatsappQr::License
  TIMEOUT_SECONDS = 30
  NOT_REQUIRED = 'not_required'.freeze

  pattr_initialize :provider

  def status
    response = get('/license/status')
    return { 'status' => NOT_REQUIRED } if response.code == 404

    body(response).slice('status', 'instance_id')
  end

  # Address of the registration page on the licensing server; after it, the browser
  # comes back to redirect_uri with ?code=
  def register_url(redirect_uri)
    data = body(get('/license/register', redirect_uri: redirect_uri))
    data['register_url'].presence || raise(WhatsappQr::Error, I18n.t('whatsapp_qr.license.already_active'))
  end

  def activate(code)
    body(get('/license/activate', code: code))
  end

  private

  def get(path, query = {})
    HTTParty.get("#{base_url}#{path}", query: query, timeout: TIMEOUT_SECONDS)
  rescue HTTParty::Error, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => e
    raise WhatsappQr::Error, I18n.t('whatsapp_qr.errors.unreachable', error: e.message.truncate(150))
  end

  def body(response)
    data = response.parsed_response
    data = {} unless data.is_a?(Hash)
    return data if response.success?

    raise WhatsappQr::Error, [data['error'], data['details']].compact_blank.join(': ').presence ||
                             I18n.t('whatsapp_qr.errors.http', code: response.code)
  end

  def base_url
    url = WhatsappQrServer.base_url(provider)
    raise WhatsappQr::Error, I18n.t('whatsapp_qr.errors.not_configured') if url.blank?

    url.delete_suffix('/')
  end
end
