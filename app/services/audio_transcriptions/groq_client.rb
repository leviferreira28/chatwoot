# Sends one audio file to GroqCloud's Whisper and returns the text.
# The form goes through Net::HTTP: HTTParty 0.24 streams multipart bodies with a file
# leaving out the blank line after the header of each text field, so Groq read the model
# name as a header ("malformed MIME header: missing colon").
class AudioTranscriptions::GroqClient
  URL = 'https://api.groq.com/openai/v1/audio/transcriptions'.freeze
  # Groq's limit for a file sent in the request body
  MAX_FILE_SIZE = 25.megabytes
  TIMEOUT_SECONDS = 120

  class Error < StandardError; end

  pattr_initialize [:setting!]

  def transcribe(file)
    response = post(file)
    raise Error, "GroqCloud #{response.code}: #{response.body.to_s.truncate(300)}" unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)['text'].to_s.strip
  rescue SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, JSON::ParserError => e
    raise Error, "GroqCloud: #{e.message.truncate(300)}"
  end

  private

  def post(file)
    uri = URI(URL)
    request = Net::HTTP::Post.new(uri)
    request['Authorization'] = "Bearer #{setting.api_key}"
    request.set_form(form_fields(file), 'multipart/form-data')
    Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: TIMEOUT_SECONDS, read_timeout: TIMEOUT_SECONDS) do |http|
      http.request(request)
    end
  end

  def form_fields(file)
    fields = [
      ['file', file, { filename: File.basename(file.path) }],
      ['model', setting.model], ['response_format', 'json'], ['temperature', '0']
    ]
    fields << ['language', setting.language] if setting.language.present?
    fields
  end
end
