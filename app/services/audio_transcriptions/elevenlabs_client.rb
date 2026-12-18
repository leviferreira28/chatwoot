# Sends one audio file to ElevenLabs Speech to Text (Scribe) and returns the text
class AudioTranscriptions::ElevenlabsClient
  URL = 'https://api.elevenlabs.io/v1/speech-to-text'.freeze
  MAX_FILE_SIZE = 25.megabytes
  TIMEOUT_SECONDS = 120

  pattr_initialize [:setting!]

  def transcribe(file)
    response = connection.post(URL, payload(file))
    response.body.is_a?(Hash) ? response.body['text'].to_s.strip : ''
  rescue Faraday::Error => e
    status = e.response&.dig(:status)
    raise AudioTranscriptions::ClientError, "elevenlabs #{status}: #{e.response&.dig(:body).to_s.truncate(300)}"
  end

  private

  def connection
    Faraday.new(headers: { 'xi-api-key' => setting.api_key }, request: { timeout: TIMEOUT_SECONDS }) do |builder|
      builder.request :multipart
      builder.response :raise_error
      builder.response :json, content_type: /\bjson$/
    end
  end

  def payload(file)
    {
      file: Faraday::Multipart::FilePart.new(file, 'application/octet-stream', File.basename(file.path)),
      model_id: setting.model,
      language_code: setting.language.presence
    }.compact
  end
end
