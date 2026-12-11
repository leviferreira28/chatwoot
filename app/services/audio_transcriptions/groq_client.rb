# Sends one audio file to GroqCloud's Whisper and returns the text. GroqCloud speaks the
# OpenAI API, so the upload goes through the ruby-openai client (Faraday multipart):
# HTTParty 0.24 streams multipart bodies with a file leaving out the blank line after the
# header of each text field, and Groq read the model name as a header
# ("malformed MIME header: missing colon").
class AudioTranscriptions::GroqClient
  URI_BASE = 'https://api.groq.com/openai/v1'.freeze
  URL = "#{URI_BASE}/audio/transcriptions".freeze
  # Groq's limit for a file sent in the request body
  MAX_FILE_SIZE = 25.megabytes
  TIMEOUT_SECONDS = 120

  class Error < StandardError; end

  pattr_initialize [:setting!]

  def transcribe(file)
    response = client.audio.transcribe(parameters: parameters(file))
    response.is_a?(Hash) ? response['text'].to_s.strip : ''
  rescue Faraday::Error => e
    status = e.response&.dig(:status)
    raise Error, "GroqCloud #{status}: #{e.response&.dig(:body).to_s.truncate(300)}"
  end

  private

  def client
    OpenAI::Client.new(access_token: setting.api_key, uri_base: URI_BASE, request_timeout: TIMEOUT_SECONDS, log_errors: false)
  end

  def parameters(file)
    { file: file, model: setting.model, response_format: 'json', temperature: '0', language: setting.language.presence }.compact
  end
end
