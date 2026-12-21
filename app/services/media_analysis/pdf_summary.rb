# The PDF analysis comes as JSON (the n8n instruction); the team and the AI agents read it as
# text. A reply that isn't that JSON is kept as it came.
class MediaAnalysis::PdfSummary
  def initialize(text)
    @text = text.to_s
  end

  def to_s
    data = JSON.parse(@text.gsub(/\A```(?:json)?|```\z/, '').strip)
    return @text unless data.is_a?(Hash)

    lines = ["#{data['tipo_documento']}: #{data['titulo']}".strip.delete_prefix(':').strip, data['resumo']]
    lines += Array(data['dados_principais']).map { |item| "- #{item}" }
    lines.compact_blank.join("\n")
  rescue JSON::ParserError
    @text
  end
end
