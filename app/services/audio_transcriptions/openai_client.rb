# Sends one audio file to a service that speaks the OpenAI transcription API (GroqCloud,
# OpenAI or a compatible server) and returns the text. The upload goes through the
# ruby-openai client (Faraday multipart): HTTParty 0.24 streams multipart bodies with a
# file leaving out the blank line after the header of each text field, and Groq read the
# model name as a header ("malformed MIME header: missing colon").
class AudioTranscriptions::OpenaiClient
  # The limit of a file sent in the request body
  MAX_FILE_SIZE = 25.megabytes
  TIMEOUT_SECONDS = 120
  # OpenAI's gpt-transcribe takes the expected languages as a list instead of one language
  LANGUAGE_LIST_MODELS = %w[gpt-transcribe].freeze

  pattr_initialize [:setting!]

  def transcribe(file)
    response = client.audio.transcribe(parameters: parameters(file))
    response.is_a?(Hash) ? response['text'].to_s.strip : ''
  rescue Faraday::Error => e
    status = e.response&.dig(:status)
    raise AudioTranscriptions::ClientError, "#{setting.provider} #{status}: #{e.response&.dig(:body).to_s.truncate(300)}"
  end

  private

  def client
    OpenAI::Client.new(access_token: setting.api_key, uri_base: setting.endpoint, request_timeout: TIMEOUT_SECONDS, log_errors: false)
  end

  def parameters(file)
    { file: file, model: setting.model, response_format: response_format, temperature: temperature }.merge(language).compact
  end

  def language_list?
    LANGUAGE_LIST_MODELS.include?(setting.model)
  end

  # gpt-transcribe answers JSON by default and has no temperature option
  def response_format
    'json' unless language_list?
  end

  def temperature
    '0' unless language_list?
  end

  def language
    return {} if setting.language.blank?

    language_list? ? { 'languages[]' => setting.language } : { language: setting.language }
  end
end
