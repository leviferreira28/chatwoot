# The models a credential may use, asked to the service itself with its key, each with its
# kind, so every picker shows what it needs: text for the writing features, transcription,
# speech or image generation for the ones that make audio and pictures (text models of
# OpenAI and Anthropic read images too). Kinds come from the model
# names, as the services don't send them.
class Credentials::ModelLister
  KINDS = [
    ['embedding', /embed/],
    ['moderation', /moderation|guard/],
    ['transcription', /whisper|transcri|stt|scribe/],
    ['speech', /tts|speech|eleven_|audio|realtime/],
    ['image', /dall-e|image|imagen|veo|sora|vision-preview/]
  ].freeze
  MAX_MODELS = 300

  class Error < StandardError; end

  pattr_initialize [:credential!]

  def perform
    response = HTTParty.get("#{credential.endpoint}/models", headers: Credentials::Tester.new(credential: credential).headers,
                                                             timeout: Credentials::Tester::TIMEOUT_SECONDS)
    raise Error, "#{response.code}: #{response.message}" unless response.success?

    ids(response.parsed_response).uniq.sort.first(MAX_MODELS).map { |id| { id: id, kind: kind_of(id) } }
  rescue HTTParty::Error, Net::OpenTimeout, Net::ReadTimeout, SocketError, Errno::ECONNREFUSED => e
    raise Error, e.message
  end

  private

  # OpenAI-style and Anthropic answers keep the models in data[].id; ElevenLabs answers a
  # list of { model_id }
  def ids(body)
    return Array(body).filter_map { |model| model['model_id'] } if credential.provider == 'elevenlabs'

    # Gemini names its models "models/gemini-…"; chat takes the name without the prefix
    Array(body.is_a?(Hash) ? body['data'] : nil).filter_map { |model| model['id']&.delete_prefix('models/') }
  end

  def kind_of(id)
    return 'speech' if credential.provider == 'elevenlabs'

    KINDS.find { |_kind, pattern| id.match?(pattern) }&.first || 'text'
  end
end
