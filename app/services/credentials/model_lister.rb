# The models a credential may use, asked to the service itself with its key, for the model
# pickers of Settings › Credenciais and Settings › IA. OpenAI also lists models that don't
# write text (images, audio, embeddings), which are left out.
class Credentials::ModelLister
  NOT_TEXT = /embedding|whisper|tts|dall-e|audio|realtime|transcri|image|moderation|search|guard|sora/
  MAX_MODELS = 200

  class Error < StandardError; end

  pattr_initialize [:credential!]

  def perform
    response = HTTParty.get("#{credential.endpoint}/models", headers: Credentials::Tester.new(credential: credential).headers,
                                                             timeout: Credentials::Tester::TIMEOUT_SECONDS)
    raise Error, "#{response.code}: #{response.message}" unless response.success?

    ids(response.parsed_response).uniq.sort.first(MAX_MODELS)
  rescue HTTParty::Error, Net::OpenTimeout, Net::ReadTimeout, SocketError, Errno::ECONNREFUSED => e
    raise Error, e.message
  end

  private

  # OpenAI-style and Anthropic answers keep the models in data[].id; ElevenLabs answers a
  # list of { model_id }
  def ids(body)
    return Array(body).filter_map { |model| model['model_id'] } if credential.provider == 'elevenlabs'

    Array(body.is_a?(Hash) ? body['data'] : nil).filter_map { |model| model['id'] }.reject { |id| id.match?(NOT_TEXT) }
  end
end
