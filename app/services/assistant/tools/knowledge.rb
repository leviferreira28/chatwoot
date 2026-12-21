# Reading tools on what the account and KzChat know: the knowledge base, the standard
# messages and KzChat's own help (the texts of its help balloons and of "Novidades")
class Assistant::Tools::Knowledge
  include Assistant::Tools::Schema

  RESULTS = 5
  # Locale file => the part of it written as help: "Novidades", help balloons, guided tours
  HELP_SOURCES = { 'novidades.json' => 'NOVIDADES', 'kzchat.json' => 'HELP_TIP', 'painel.json' => 'TOUR' }.freeze
  HELP_LOCALE_DIR = Rails.root.join('app/javascript/dashboard/i18n/locale/pt_BR')

  pattr_initialize [:account!]

  def tools
    [
      Assistant::Tool.new(name: 'search_knowledge_base', action: false, handler: method(:search_knowledge_base),
                          description: 'Busca na base de conhecimento da empresa (planos, procedimentos, regras, perguntas frequentes).',
                          parameters: object({ query: string('Palavras da dúvida') }, required: ['query'])),
      Assistant::Tool.new(name: 'search_standard_messages', action: false, handler: method(:search_standard_messages),
                          description: 'Busca nas mensagens padrão (respostas prontas) cadastradas no KzChat.',
                          parameters: object({ query: string('Palavras do assunto') }, required: ['query'])),
      Assistant::Tool.new(name: 'kzchat_help', action: false, handler: method(:kzchat_help),
                          description: 'Explica como usar o KzChat: telas, botões e recursos, pelos textos de ajuda e das Novidades.',
                          parameters: object({ query: string('O que o atendente quer fazer no sistema') }, required: ['query']))
    ]
  end

  private

  def search_knowledge_base(arguments)
    articles = account.knowledge_articles.active.select(:id)
    chunks = KnowledgeChunk.where(account_id: account.id, knowledge_article_id: articles).search(arguments[:query], limit: RESULTS)
    return I18n.t('assistant.results.nothing_found') if chunks.empty?

    chunks.map(&:content).join("\n\n---\n\n")
  end

  def search_standard_messages(arguments)
    words = arguments[:query].to_s.downcase.scan(/[\p{L}\p{N}]{3,}/).first(8)
    return I18n.t('assistant.results.nothing_found') if words.empty?

    found = account.canned_responses.where(standard_message_condition(words)).limit(RESULTS)
    return I18n.t('assistant.results.nothing_found') if found.empty?

    found.map { |response| "/#{response.short_code}: #{response.content}" }.join("\n\n")
  end

  def standard_message_condition(words)
    table = CannedResponse.arel_table
    words.map { |word| table[:content].matches("%#{word}%").or(table[:short_code].matches("%#{word}%")) }.reduce(:or)
  end

  # The help texts ranked by how many of the question's words they have
  def kzchat_help(arguments)
    words = arguments[:query].to_s.downcase.scan(/[\p{L}\p{N}]{4,}/).uniq
    ranked = help_texts.map { |text| [text, words.count { |word| text.downcase.include?(word) }] }
    best = ranked.select { |_text, hits| hits.positive? }.max_by(RESULTS) { |_text, hits| hits }.map(&:first)
    best.any? ? best.join("\n\n") : I18n.t('assistant.results.nothing_found')
  end

  def help_texts
    @help_texts ||= HELP_SOURCES.flat_map do |file, key|
      path = HELP_LOCALE_DIR.join(file)
      path.exist? ? leaf_texts(JSON.parse(path.read)[key]) : []
    end + screen_help_texts
  end

  # The help of each settings screen: its title and HELP text with the hints of its fields
  # (such as Filtros de mensagens and its "Só para estes números")
  def screen_help_texts
    HELP_LOCALE_DIR.glob('*.json').flat_map { |path| screen_helps(JSON.parse(path.read)) }
  end

  def screen_helps(node)
    return [] unless node.is_a?(Hash)

    own = node['HELP'].is_a?(String) ? [screen_help(node)] : []
    own + node.values.flat_map { |value| screen_helps(value) }
  end

  def screen_help(node)
    hints = node.filter_map do |key, value|
      label = node[key.delete_suffix('_HINT')]
      "#{label}: #{value}" if key.end_with?('_HINT') && value.is_a?(String) && label.is_a?(String)
    end
    [[node['TITLE'], node['HELP']].select { |text| text.is_a?(String) }.join(': '), *hints].join(' ')
  end

  # Title and text side by side where an entry has both
  def leaf_texts(node)
    return [] unless node.is_a?(Hash)
    return ["#{node['TITLE']}: #{node['TEXT']}"] if node['TITLE'].is_a?(String) && node['TEXT'].is_a?(String)

    node.values.flat_map { |value| value.is_a?(String) ? [value] : leaf_texts(value) }
  end
end
