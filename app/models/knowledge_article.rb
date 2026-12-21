# == Schema Information
#
# Table name: knowledge_articles
#
#  id             :bigint           not null, primary key
#  active         :boolean          default(TRUE), not null
#  agent_mode     :string           default("search"), not null
#  agents         :string           default([]), not null, is an Array
#  category       :string
#  content        :text             default(""), not null
#  content_format :string           default("text"), not null
#  file_name      :string
#  group_name     :string
#  keywords       :text             default(""), not null
#  priority       :integer          default(40), not null
#  source         :string           default("text"), not null
#  source_url     :string
#  title          :string           not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  account_id     :bigint           not null
#
# Indexes
#
#  index_knowledge_articles_on_account_id  (account_id)
#

# A piece of the account's knowledge base (Settings › Base de conhecimento) the agent's
# assistant answers from: typed, read from a file or from a web page. Its text is split into
# chunks of about CHUNK_SIZE characters, which the search ranks.
# For the AI agents an article is either always in their prompt ("always") or found by the
# consultar_base_conhecimento tool ("search"), for the agent roles it lists (triagem, comercial,
# suporte...; none or "todos": every role). The role, not the name the customer sees. An
# "assistant" article is read only by the team's assistant (K-Zé), never by the AI agents.
class KnowledgeArticle < ApplicationRecord
  SOURCES = %w[text file url].freeze
  AGENT_MODES = %w[search always assistant].freeze
  FORMATS = %w[text json].freeze
  ALL_AGENTS = 'todos'.freeze
  CHUNK_SIZE = 1500
  MAX_CONTENT = 300_000

  belongs_to :account
  has_many :chunks, class_name: 'KnowledgeChunk', dependent: :delete_all

  validates :title, presence: true, length: { maximum: 200 }
  validates :content, presence: true, length: { maximum: MAX_CONTENT }
  validates :source, inclusion: { in: SOURCES }
  validates :source_url, presence: true, if: -> { source == 'url' }
  validates :agent_mode, inclusion: { in: AGENT_MODES }
  validates :content_format, inclusion: { in: FORMATS }
  validates :priority, numericality: { only_integer: true, in: 0..100 }
  validates :category, :group_name, length: { maximum: 100 }
  validates :keywords, length: { maximum: 2000 }
  validate :json_content, if: -> { content_format == 'json' }

  before_validation :normalize_agents
  after_save :rebuild_chunks, if: -> { saved_change_to_content? || saved_change_to_title? || saved_change_to_keywords? }

  scope :active, -> { where(active: true) }
  # The articles an agent reads: those with no agent, "todos", its role or its name
  scope :for_agent, lambda { |role_or_names|
    names = ([ALL_AGENTS] + Array(role_or_names).compact_blank.map { |name| name.to_s.downcase }).uniq
    where(agents: []).or(where(arel_table[:agents].overlaps(names)))
  }

  private

  def normalize_agents
    self.agents = Array(agents).map { |agent| agent.to_s.strip.downcase }.compact_blank.uniq
  end

  def json_content
    JSON.parse(content.to_s)
  rescue JSON::ParserError
    errors.add(:content, :invalid)
  end

  # By paragraphs, so a chunk rarely cuts a step in half; the title and the keywords go in
  # each chunk, so a search finds them
  def rebuild_chunks
    chunks.delete_all
    heading = [title, keywords.presence].compact.join("\n")
    pieces.each_with_index do |piece, index|
      chunks.create!(account_id: account_id, position: index, content: "#{heading}\n#{piece}")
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
