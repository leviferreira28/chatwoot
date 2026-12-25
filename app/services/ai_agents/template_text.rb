# Fills a ready-made agent's text with the company's data when the agent is created (or
# updated from the template): [[tv]] becomes the name typed for the product, [[#tv]]…[[/tv]]
# stays only when the company offers it and [[^tv]]…[[/tv]] only when it doesn't. A value left
# as it came keeps the template's default. The {{empresa}} and other double-brace variables
# are not touched: they are filled in each conversation (AiAgents::PromptBuilder).
class AiAgents::TemplateText
  # A block without another block opening inside it, so nested blocks close from the inside out
  BLOCK = %r{\[\[([#^])(\w+)\]\]((?:(?!\[\[[#^]\w+\]\]).)*?)\[\[/\2\]\]}m
  VALUE = /\[\[(\w+)\]\]/

  # values: { 'tv' => 'KzPlay' | '' } (blank: not offered); fields with their text
  pattr_initialize :text, :values

  def perform
    # A marker alone on its line takes the line break with it, so a removed block leaves no blank line
    filled = text.to_s.gsub(%r{^(\[\[[#^/]\w+\]\])\n}, '\\1')
    filled = filled.gsub(BLOCK) { block(Regexp.last_match) } while filled.match?(BLOCK)
    filled.gsub(VALUE) { values[Regexp.last_match(1)].to_s }.gsub(/\n{3,}/, "\n\n")
  end

  private

  def block(match)
    offered = values[match[2]].present?
    keep = match[1] == '#' ? offered : !offered
    keep ? match[3] : ''
  end
end
