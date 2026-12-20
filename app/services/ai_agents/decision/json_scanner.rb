# Finds every complete JSON object with an "acao" key in the model's text, skipping code
# fences and anything around them; braces inside strings don't count. An object wrapped in
# "output" is unwrapped. An invalid object is skipped, not the whole answer.
class AiAgents::Decision::JsonScanner
  pattr_initialize :text

  def objects
    source = text.gsub(/```json\s*/i, '').gsub(/```\s*/, '').strip
    spans(source).filter_map { |span| decision_in(source[span]) }
  end

  private

  def spans(source)
    found = []
    state = { depth: 0, start: nil, in_string: false, escaped: false }
    source.each_char.with_index do |char, index|
      next if string_char?(char, state)

      found << (state[:start]..index) if brace_closes?(char, index, state)
    end
    found
  end

  # Tracks strings and escapes; true while the character belongs to a string
  def string_char?(char, state)
    if state[:escaped]
      state[:escaped] = false
      return true
    end
    return state[:escaped] = true if char == '\\' && state[:in_string]

    state[:in_string] = !state[:in_string] if char == '"'
    char == '"' || state[:in_string]
  end

  def brace_closes?(char, index, state)
    if char == '{'
      state[:start] = index if state[:depth].zero?
      state[:depth] += 1
    elsif char == '}' && state[:depth].positive?
      state[:depth] -= 1
      return state[:depth].zero? && !state[:start].nil?
    end
    false
  end

  def decision_in(json_text)
    object = JSON.parse(json_text)
    object = object['output'] if object.is_a?(Hash) && object['output'].is_a?(Hash)
    object if object.is_a?(Hash) && object.key?('acao')
  rescue JSON::ParserError
    nil
  end
end
