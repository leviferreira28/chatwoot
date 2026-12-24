# The ZapSign API (https://docs.zapsign.com.br) with the account's ZapSign key (Configuração ›
# Integração › ZapSign; production, or the sandbox base URL): the dynamic models (Modelos), a
# document created from one, its details, its deletion and the webhook that follows it.
class Zapsign::Client
  TIMEOUT_SECONDS = 20
  MAX_TEMPLATE_PAGES = 5

  class Error < StandardError; end

  pattr_initialize :credential

  # nil while the account has ZapSign turned off (its key stays saved), except for canceling a
  # contract already sent (even_off)
  def self.for(account, even_off: false)
    own = account.credentials.find_by(provider: 'zapsign')
    return if own && off?(own) && !even_off

    credential = own || Credential.available_to(account).find_by(provider: 'zapsign')
    credential && new(credential)
  end

  def self.off?(credential)
    credential.settings.to_h['disabled'] == true
  end

  # The active models, up to MAX_TEMPLATE_PAGES pages of 20
  def templates
    (1..MAX_TEMPLATE_PAGES).each_with_object([]) do |page, all|
      body = request(:get, '/templates/', query: { page: page })
      all.concat(Array(body['results']).reject { |template| template['active'] == false })
      break all if body['next'].blank?
    end
  end

  def template(token)
    request(:get, "/templates/#{token}/")
  end

  def create_document(body)
    request(:post, '/models/create-doc/', body: body.to_json)
  end

  # A contract that is already a PDF (one generated in HubSoft, filled in), sent as base64
  def upload_document(body)
    request(:post, '/docs/', body: body.to_json)
  end

  def document(token)
    request(:get, "/docs/#{token}/")
  end

  # Soft delete at ZapSign: the document leaves the account's list and its link stops working
  def delete_document(token)
    request(:delete, "/docs/#{token}/")
  end

  # Sends this document's events (signed, refused, deleted) to KzChat, with the header that proves them
  def follow_document(token, url:, secret:)
    request(:post, '/user/company/webhook/', body: { url: url, type: '', doc_token: token,
                                                     headers: [{ name: 'Authorization', value: "Bearer #{secret}" }] }.to_json)
  end

  private

  def request(method, path, options = {})
    response = HTTParty.public_send(method, "#{credential.endpoint}#{path}",
                                    { timeout: TIMEOUT_SECONDS, headers: headers }.merge(options))
    raise Error, "#{response.code}: #{reason(response)}".truncate(200) unless response.success?

    response.parsed_response
  rescue HTTParty::Error, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => e
    raise Error, e.message.truncate(200)
  end

  def headers
    { 'Authorization' => "Bearer #{credential.api_key}", 'Content-Type' => 'application/json' }
  end

  def reason(response)
    body = response.parsed_response
    body.is_a?(Hash) ? (body['detail'] || body['message'] || body.to_s) : response.message
  end
end
