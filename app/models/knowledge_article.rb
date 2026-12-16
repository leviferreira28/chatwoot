# == Schema Information
#
# Table name: knowledge_articles
#
#  id         :bigint           not null, primary key
#  content    :text             default(""), not null
#  file_name  :string
#  source     :string           default("text"), not null
#  source_url :string
#  title      :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  account_id :bigint           not null
#
# Indexes
#
#  index_knowledge_articles_on_account_id  (account_id)
#

# A piece of the account's knowledge base (Settings › Base de conhecimento) the agent's
# assistant answers from: typed, read from a file or from a web page. Its text is split into
# chunks of about CHUNK_SIZE characters, which the search ranks.
class KnowledgeArticle < ApplicationRecord
  SOURCES = %w[text file url].freeze
  CHUNK_SIZE = 1500
  MAX_CONTENT = 300_000

  belongs_to :account
  has_many :chunks, class_name: 'KnowledgeChunk', dependent: :delete_all

  validates :title, presence: true, length: { maximum: 200 }
  validates :content, presence: true, length: { maximum: MAX_CONTENT }
  validates :source, inclusion: { in: SOURCES }
  validates :source_url, presence: true, if: -> { source == 'url' }

  after_save :rebuild_chunks, if: -> { saved_change_to_content? || saved_change_to_title? }

  private

  # By paragraphs, so a chunk rarely cuts a step in half; the title goes in each chunk
  def rebuild_chunks
    chunks.delete_all
    pieces.each_with_index do |piece, index|
      chunks.create!(account_id: account_id, position: index, content: "#{title}\n#{piece}")
    end
  end

  def pieces
    result = []
    current = []
    content.split(/\n{2,}/).map(&:strip).compact_blank.each do |paragraph|
      if current.any? && (current.sum(&:length) + paragraph.length) > CHUNK_SIZE
        result << current.join("\n\n")
        current = []
      end
      current << paragraph
    end
    result << current.join("\n\n") if current.any?
    result
  end
end
