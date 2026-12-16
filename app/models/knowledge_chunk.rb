# == Schema Information
#
# Table name: knowledge_chunks
#
#  id                   :bigint           not null, primary key
#  content              :text             not null
#  position             :integer          default(0), not null
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  account_id           :bigint           not null
#  knowledge_article_id :bigint           not null
#
# Indexes
#
#  index_knowledge_chunks_on_account_id               (account_id)
#  index_knowledge_chunks_on_content_search           (to_tsvector('portuguese'::regconfig, content)) USING gin
#  index_knowledge_chunks_on_knowledge_article_id     (knowledge_article_id)
#

# A part of a knowledge article, found by Postgres full-text search in Portuguese: any of
# the question's words counts, the chunks with more of them first
class KnowledgeChunk < ApplicationRecord
  SEARCH_CONFIG = 'portuguese'.freeze
  MIN_WORD_LENGTH = 3

  belongs_to :account
  belongs_to :knowledge_article

  def self.search(query, limit: 5)
    tsquery = query_node(query)
    return none if tsquery.nil?

    vector = Arel::Nodes::NamedFunction.new('to_tsvector', [Arel::Nodes.build_quoted(SEARCH_CONFIG), arel_table[:content]])
    rank = Arel::Nodes::NamedFunction.new('ts_rank', [vector, tsquery])
    where(Arel::Nodes::InfixOperation.new('@@', vector, tsquery)).order(rank.desc).limit(limit)
  end

  # "como faço promessa de pagamento" -> como | faço | promessa | pagamento (only letters and
  # digits reach to_tsquery)
  def self.query_node(query)
    words = query.to_s.downcase.scan(/[\p{L}\p{N}]+/).select { |word| word.length >= MIN_WORD_LENGTH }.uniq.first(20)
    return if words.empty?

    Arel::Nodes::NamedFunction.new('to_tsquery', [Arel::Nodes.build_quoted(SEARCH_CONFIG), Arel::Nodes.build_quoted(words.join(' | '))])
  end
end
