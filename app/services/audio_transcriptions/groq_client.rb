# Sends one audio file to GroqCloud's Whisper and returns the text.
class AudioTranscriptions::GroqClient
  URL = 'https://api.groq.com/openai/v1/audio/transcriptions'.freeze
  # Groq's limit for a file sent in the request body
  MAX_FILE_SIZE = 25.megabytes

  class Error < StandardError; end

  pattr_initialize [:setting!]

  def transcribe(file)
    response = HTTParty.post(URL, headers: { 'Authorization' => "Bearer #{setting.api_key}" },
                                  multipart: true, body: request_body(file), timeout: 120)
    raise Error, "GroqCloud #{response.code}: #{response.body.to_s.truncate(300)}" unless response.success?

    response.parsed_response['text'].to_s.strip
  end

  private

  def request_body(file)
    body = { file: file, model: setting.model, response_format: 'json', temperature: '0' }
    body[:language] = setting.language if setting.language.present?
    body
  end
end
