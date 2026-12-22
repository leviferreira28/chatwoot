# Sends one customer image or PDF and the instruction to OpenAI (Chat Completions) and returns
# the text it wrote. OpenAI does not read video: those go to Gemini (MediaAnalysis::AnalyzeService
# skips this provider for them).
class MediaAnalysis::OpenaiClient
  TIMEOUT = 90

  class Error < StandardError; end

  pattr_initialize [:credential!, :model!]

  def describe(data, mime_type, prompt)
    response = HTTParty.post("#{credential.endpoint}/chat/completions", headers: headers, body: body(data, mime_type, prompt).to_json,
                                                                         timeout: TIMEOUT)
    raise Error, "#{response.code}: #{response.parsed_response.to_s.first(300)}" unless response.success?

    response.parsed_response.dig('choices', 0, 'message', 'content').to_s
  rescue Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNREFUSED, SocketError => e
    raise Error, e.message
  end

  private

  def headers
    { 'Authorization' => "Bearer #{credential.api_key}", 'Content-Type' => 'application/json' }
  end

  def body(data, mime_type, prompt)
    { model: model, messages: [{ role: 'user', content: [{ type: 'text', text: prompt }, file_part(data, mime_type)] }] }
  end

  # An image goes as a data URL; a PDF as a file
  def file_part(data, mime_type)
    data_url = "data:#{mime_type};base64,#{Base64.strict_encode64(data)}"
    return { type: 'image_url', image_url: { url: data_url } } if mime_type.start_with?('image/')

    { type: 'file', file: { filename: 'documento.pdf', file_data: data_url } }
  end
end
