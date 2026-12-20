# The line breaks of the AI's reply, as the n8n flows set them before splitting it into
# balloons: list items on their own line, a new line after the end of a sentence (not after
# an abbreviation, an initial or a list number), a blank line before a question and after a
# list, no trailing spaces and at most one blank line in a row.
class AiAgents::ReplyFormatter::Breaks
  ITEM_START = /(?:\d{1,2}[.)]|[-•])[ \t]/
  # A list item followed by a line that is not another item
  LIST_END = /(\A|\n)(#{ITEM_START}[^\n]*)\n(?!#{ITEM_START})(?=\S)/
  # A period after an abbreviation, an initial (J. Silva) or one or two digits (1. item, R$ 99,90.)
  NOT_SENTENCE_END = /(?<![A-Za-z0-9_])(?:#{AiAgents::ReplyFormatter::ABBREVIATIONS.join('|')}|[A-Z]|\d{1,2})\z/
  SENTENCE_END = /([.!?…]|#{AiAgents::ReplyFormatter::EMOJI})[ \t]+(?=#{AiAgents::ReplyFormatter::UPPERCASE})/

  pattr_initialize :text

  def perform
    message = text.strip
                  .gsub(/;\s*(\d{1,2}[.)]\s)/, "\n\\1")
                  .gsub(/([^\n])[ \t]+(\d{1,2}[.)][ \t]|•[ \t])/, "\\1\n\\2")
    message = message.split("\n", -1).map { |line| break_sentences(line) }.join("\n")
    message.gsub(/([^\n])\n(?=[^\n]*\?[ \t]*(?:\n|\z))/, "\\1\n\n")
           .gsub(LIST_END, "\\1\\2\n\n")
           .gsub(/[ \t]+\n/, "\n")
           .gsub(/\n{3,}/, "\n\n")
           .strip
  end

  private

  # A list item keeps its line; elsewhere each sentence goes on its own line
  def break_sentences(line)
    return line if line.match?(AiAgents::ReplyFormatter::ITEM)

    line.gsub(SENTENCE_END) do
      match = Regexp.last_match
      ends_sentence?(match.pre_match, match[1]) ? "#{match[1]}\n" : match[0]
    end
  end

  def ends_sentence?(before, mark)
    return !marker_emoji?(before) if mark.match?(AiAgents::ReplyFormatter::EMOJI)
    return true unless mark == '.'

    !before.match?(NOT_SENTENCE_END)
  end

  # "1. 📍 Contrato": an emoji marking a list item or a line, not an end of sentence
  def marker_emoji?(before)
    before.match?(/\A(?:\d{1,2}[.)]|[-•])?[ \t]*\z/)
  end
end
