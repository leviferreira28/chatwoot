# The AI's reply as the customer receives it on WhatsApp, as the n8n flows' last code step did
# ("Code3"): markdown cleaned to WhatsApp formatting, list items and sentences on their own
# lines, a question or a section title opening a new balloon, a PIX code alone in its own
# balloon, and balloons of about MAX_CHARS joined while they fit. More than MAX_PARTS
# balloons is an anomalous answer: too_many is set and a person takes over.
class AiAgents::ReplyFormatter
  MAX_CHARS = 350
  # Above this a piece is cut by force (line, then end of sentence, then space)
  HARD_LIMIT = 600
  # A short paragraph may pass MAX_CHARS by 25% so it isn't left alone
  SHORT = 120
  MAX_PARTS = 6

  PIX = /00020(?:126|101)\S{30,}/
  ITEM = /\A(?:\d{1,2}[.)]|[-•])[ \t]/
  EMOJI = /\p{Extended_Pictographic}\uFE0F?/
  # A short line starting with an emoji, "*Título*" / "*Título:*", or a short "Título:"
  TITLE = /\A(?:#{EMOJI}[ \t]*[^\n]{2,40}|\*[^\n*]{2,40}\*:?|[^\n:]{2,40}:\*?)[ \t]*\z/
  UPPERCASE = /[A-ZÁÉÍÓÚÂÊÔÃÕÇ]/
  # Words a period doesn't end a sentence after (Sr. Silva, Av. Brasil, Apto. 2)
  # An italic, bold or strike span that crosses a line break, which WhatsApp shows with the
  # markers as plain text: each line gets its own markers
  MULTILINE_STYLE = /(^|[\s(])([_*~])(?!\s)([^_*~]*\n[^_*~]*?)(?<!\s)\2(?=$|[\s.,!?;:)])/
  ABBREVIATIONS = %w[Sr Sra Srta Dr Dra Prof Profa Eng Av Tv Trav Al Rod Est Pç Pça Qd Lt Bl Ap Apto Cj Jd Vl Pq Lj Ed Cond Km Nº
                     Ref Obs Tel Cel Ltda Cia].freeze

  Result = Struct.new(:parts, :too_many)

  def self.perform(text)
    new(text).perform
  end

  def initialize(text)
    @text = text.to_s
  end

  def perform
    message = per_line_styles(AiAgents::ReplyFormatter::Breaks.new(clean_markdown(@text)).perform)
    return Result.new([], false) if message.blank?

    parts = group(glue_titles(blocks_of(message)))
    Result.new(parts, parts.size > MAX_PARTS)
  end

  private

  # Literal "\n", images and links as plain URLs ("text: url"), no bold around URLs, no
  # headings, and markdown bold (**) as WhatsApp bold (*)
  def clean_markdown(text)
    text.gsub('\n', "\n")
        .gsub(%r{!\[.*?\]\((https?://[^\s)]+)\)}, '\1')
        .gsub(%r{\[([^\]]*?)\]\((https?://[^\s)]+)\)}) { link_text(Regexp.last_match(1), Regexp.last_match(2)) }
        .gsub(%r{\*?(https?://[^\s)*]+)\*?}, '\1')
        .gsub(/^[ \t]*\#{1,6}[ \t]+/, '')
        .gsub('**', '*')
  end

  def per_line_styles(text)
    text.gsub(MULTILINE_STYLE) do
      lead, mark, content = Regexp.last_match.captures
      lead + content.split("\n").map { |line| line.strip.empty? ? line : "#{mark}#{line.strip}#{mark}" }.join("\n")
    end
  end

  def link_text(label, url)
    label.present? && label != url ? "#{label}: #{url}" : url
  end

  # Paragraphs; a paragraph with a PIX code split line by line to isolate it; big ones divided
  def blocks_of(message)
    message.split(/\n\s*\n/).map(&:strip).compact_blank
           .flat_map { |paragraph| paragraph.match?(PIX) ? paragraph.split("\n").map(&:strip).compact_blank : [paragraph] }
           .flat_map { |paragraph| divide_by_lines(paragraph) }
  end

  # A big paragraph splits at its lines into balanced pieces; a list stays together
  def divide_by_lines(text)
    return [text] if text.length <= MAX_CHARS

    segments = text.split("\n").each_with_object([]) do |line, list|
      if line.match?(ITEM) && list.any?
        list[-1] = "#{list.last}\n#{line}"
      else
        list << line
      end
    end
    return hard_split(text) if segments.size < 2

    balanced(segments, text.length).flat_map { |piece| hard_split(piece) }
  end

  def balanced(segments, total)
    count = (total.to_f / MAX_CHARS).ceil
    target = total.to_f / count
    pieces = []
    current = ''
    segments.each do |segment|
      joined = current.empty? ? segment : "#{current}\n#{segment}"
      if current.present? && pieces.size < count - 1 && (current.length - target).abs < (joined.length - target).abs
        pieces << current
        current = segment
      else
        current = joined
      end
    end
    pieces << current if current.present?
    pieces
  end

  def hard_split(text, limit = HARD_LIMIT)
    pieces = []
    rest = text
    while rest.length > limit
      cut = cut_point(rest[0, limit], limit)
      pieces << rest[0, cut].strip
      rest = rest[cut..].strip
    end
    pieces << rest if rest.present?
    pieces
  end

  def cut_point(window, limit)
    cut = window.rindex("\n") || -1
    cut = [window.rindex('. '), window.rindex('! '), window.rindex('? ')].compact.max.to_i + 1 if cut < limit * 0.5
    cut = window.rindex(' ') || -1 if cut < limit * 0.5
    cut.positive? ? cut : limit
  end

  # A loose title or intro line goes with the block after it
  def glue_titles(blocks)
    glue = false
    blocks.each_with_object([]) do |block, list|
      pix = block.match?(PIX)
      if glue && list.any? && !pix
        list[-1] = "#{list.last}\n\n#{block}"
      else
        list << block
      end
      glue = !pix && loose_title?(block)
    end
  end

  def loose_title?(block)
    block.exclude?("\n") && (block.match?(TITLE) || (block.length <= 80 && block.match?(/:\*?\s*\z/)))
  end

  def group(paragraphs)
    parts = []
    current = ''
    paragraphs.each do |paragraph|
      if paragraph.match?(PIX)
        parts << current if current.present?
        parts << paragraph.gsub(/\A\*+|\*+\z/, '').strip
        current = ''
      elsif current.present? && opens_balloon?(paragraph)
        parts << current
        current = paragraph
      else
        current = add_to(parts, current, paragraph)
      end
    end
    parts << current if current.present?
    parts
  end

  # A question or a section title starts a new balloon
  def opens_balloon?(paragraph)
    first_line = paragraph.split("\n").first.to_s
    first_line.match?(/\?\s*\z/) || first_line.match?(TITLE)
  end

  def add_to(parts, current, paragraph)
    joined = current.present? ? "#{current}\n\n#{paragraph}" : paragraph
    limit = paragraph.length <= SHORT ? MAX_CHARS * 1.25 : MAX_CHARS
    return joined if joined.length <= limit

    parts << current if current.present?
    paragraph
  end
end
