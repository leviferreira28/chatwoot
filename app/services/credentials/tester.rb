# "Testar" on a credential: one small call to the service, which says whether the key works
# and, when it doesn't, the service's own reason
class Credentials::Tester
  TIMEOUT_SECONDS = 15
  ANTHROPIC_VERSION = '2023-06-01'.freeze

  pattr_initialize [:credential!]

  # { ok: true } or { ok: false, error: "401: Invalid API key" }
  def perform
    return { ok: false, error: I18n.t('credentials.errors.no_test_address') } if test_url.nil?

    response = HTTParty.get(test_url, headers: headers, timeout: TIMEOUT_SECONDS)
    return { ok: true } if response.success?

    { ok: false, error: "#{response.code}: #{reason(response)}".truncate(200) }
  rescue HTTParty::Error, Net::OpenTimeout, Net::ReadTimeout, SocketError, Errno::ECONNREFUSED => e
    { ok: false, error: e.message.truncate(200) }
  end

  # The service's own way of sending the key (also used by Credentials::ModelLister)
  def headers
    case credential.provider
    when 'anthropic' then { 'x-api-key' => credential.api_key, 'anthropic-version' => ANTHROPIC_VERSION }
    when 'elevenlabs' then { 'xi-api-key' => credential.api_key }
    else { 'Authorization' => "Bearer #{credential.api_key}" }
    end
  end

  private

  # A token has no standard address to try: its own base URL, when given
  def test_url
    return credential.base_url.presence if credential.provider == 'token'

    case credential.provider
    when 'elevenlabs' then "#{credential.endpoint}/user"
    when 'zapsign' then "#{credential.endpoint}/templates/"
    else "#{credential.endpoint}/models"
    end
  end

  def reason(response)
    body = response.parsed_response
    return response.message unless body.is_a?(Hash)

    error = body['error'] || body['detail']
    message = error.is_a?(Hash) ? error['message'] : error
    message.presence || response.message
  end
end
