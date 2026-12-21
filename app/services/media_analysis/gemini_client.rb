# Sends one customer file (image, PDF or video) and the instruction to Gemini and returns
# the text it wrote. The file goes inline, which Gemini takes up to MAX_FILE_SIZE.
class MediaAnalysis::GeminiClient
  BASE_URL = 'https://generativelanguage.googleapis.com/v1beta'.freeze
  MAX_FILE_SIZE = 20.megabytes
  TIMEOUT = 90

  class Error < StandardError; end

  pattr_initialize [:setting!]

  def describe(data, mime_type, prompt)
    response = HTTParty.post(url, headers: headers, body: body(data, mime_type, prompt).to_json, timeout: TIMEOUT)
    raise Error, "#{response.code}: #{response.parsed_response.to_s.first(300)}" unless response.success?

    Array(response.parsed_response.dig('candidates', 0, 'content', 'parts')).filter_map { |part| part['text'] }.join("\n")
  rescue Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNREFUSED, SocketError => e
    raise Error, e.message
  end

  private

  # Gemini lists its models as "models/gemini-…"; the address takes the name alone
  def url
    "#{BASE_URL}/models/#{setting.model_to_use.to_s.delete_prefix('models/')}:generateContent"
  end

  def headers
    { 'x-goog-api-key' => setting.credential.api_key, 'Content-Type' => 'application/json' }
  end

  def body(data, mime_type, prompt)
    { contents: [{ parts: [{ text: prompt }, { inline_data: { mime_type: mime_type, data: Base64.strict_encode64(data) } }] }] }
  end
end
