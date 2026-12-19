# Imports the knowledge base exported from the old n8n Postgres table (base_conhecimento):
# a JSON list of rows, or an object holding that list, with titulo, conteudo, formato,
# categoria, agrupador, palavras_chave, prioridade, agente and ativo. Rows whose title the
# account already has are skipped, so importing twice does not duplicate them. Every row
# comes in "search" mode; the administrator picks on the screen what is always in the prompt.
class KnowledgeBase::Importer
  class Error < StandardError; end

  pattr_initialize [:account!, :data!]

  def perform
    KnowledgeArticle.transaction do
      new_rows.each { |row| account.knowledge_articles.create!(attributes(row)) }
    end
    { created: new_rows.size, skipped: rows.size - new_rows.size }
  rescue ActiveRecord::RecordInvalid => e
    raise Error, I18n.t('knowledge_base.import.invalid_row', title: e.record.title, error: e.record.errors.full_messages.to_sentence)
  end

  private

  def new_rows
    @new_rows ||= begin
      existing = account.knowledge_articles.pluck(:title)
      rows.reject { |row| existing.include?(row['titulo'].to_s.strip) }
    end
  end

  def rows
    @rows ||= begin
      list = data.is_a?(Hash) ? data.values.find { |value| value.is_a?(Array) } : data
      raise Error, I18n.t('knowledge_base.import.no_rows') unless list.is_a?(Array) && list.all?(Hash)

      list
    end
  end

  def attributes(row)
    content_attributes(row).merge(agent_attributes(row))
  end

  def content_attributes(row)
    format = row['formato'].to_s == 'json' ? 'json' : 'text'
    { title: row['titulo'].to_s.strip, content: row['conteudo'].to_s.strip, source: 'text', content_format: format }
  end

  def agent_attributes(row)
    {
      category: row['categoria'].presence, group_name: row['agrupador'].presence, keywords: row['palavras_chave'].to_s,
      priority: (row['prioridade'].presence || 40).to_i, agents: [row['agente'].presence].compact,
      active: !row['ativo'].to_s.casecmp?('false')
    }
  end
end
