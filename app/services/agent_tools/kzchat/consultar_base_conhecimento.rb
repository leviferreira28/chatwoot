# Looks up the knowledge base for the agent: the active articles in consulta mode that the
# agent reads, ranked by the words of the term (title, keywords and text), optionally of one
# category. The answer keeps to a character budget: the best item always comes, the next
# ones only while they fit, so three big catalogs don't go to the model at once. A test on
# the Tools screen reads the articles of every agent.
class AgentTools::Kzchat::ConsultarBaseConhecimento < AgentTools::Base
  NAME = 'consultar_base_conhecimento'.freeze
  INTEGRATION = 'kzchat'.freeze
  RESULTS = 3
  # The largest KzNet catalog has about 14 thousand characters
  MAX_CONTENT = 15_000
  BUDGET = 16_000
  PARAMETERS = {
    type: 'object',
    properties: {
      termo: { type: 'string', description: 'Palavras do que o cliente quer saber' },
      categoria: { type: 'string', description: 'Categoria da base, se souber (ex.: planos_residenciais, suporte_wifi)' }
    },
    required: ['termo']
  }.freeze

  def perform(arguments)
    found = matching_articles(arguments['termo'].to_s, arguments['categoria'].presence)
    return success(text('nada_encontrado'), 'itens' => []) if found.empty?

    items = within_budget(found.map { |article| present(article) })
    success(text('encontrado', count: items.size), 'itens' => items)
  end

  private

  def matching_articles(term, category)
    scope = articles_scope(category)
    chunks = KnowledgeChunk.where(account_id: context.account.id, knowledge_article_id: scope.select(:id)).search(term, limit: RESULTS * 4)
    ids = chunks.map(&:knowledge_article_id).uniq.first(RESULTS)
    scope.where(id: ids).index_by(&:id).values_at(*ids).compact
  end

  # The consulta items the agent reads (every agent's in a test of the Tools screen)
  def articles_scope(category)
    scope = context.account.knowledge_articles.active.where(agent_mode: 'search')
    scope = scope.for_agent([context.agent_role, context.agent]) unless context.simulate
    category ? scope.where(category: category) : scope
  end

  def within_budget(items)
    used = 0
    items.each_with_index.take_while do |item, index|
      used += item['conteudo'].length
      index.zero? || used <= BUDGET
    end.map(&:first)
  end

  def present(article)
    { 'titulo' => article.title, 'categoria' => article.category, 'conteudo' => article.content.truncate(MAX_CONTENT) }
  end
end
