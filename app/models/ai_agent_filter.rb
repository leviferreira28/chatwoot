# == Schema Information
#
# Table name: ai_agent_filters
#
#  id            :bigint           not null, primary key
#  active        :boolean          default(TRUE), not null
#  filter_action :string           not null
#  hits          :integer          default(0), not null
#  inbox_ids     :integer          default([]), not null, is an Array
#  match_type    :string           not null
#  pattern       :string           default(""), not null
#  phones        :string           default([]), not null, is an Array
#  reply_text    :text             default(""), not null
#  scope         :string           default("any"), not null
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  account_id    :bigint           not null
#
# Indexes
#
#  index_ai_agent_filters_on_account_id  (account_id)
#

# A filter of the AI agents (Agentes › Filtros de mensagens): a customer message that matches
# it never reaches the AI, and KzChat ignores it, closes the conversation, answers a fixed
# text, hands it to a person or (a test command) clears the conversation's memory. It may
# hold only for the first message, some channels or some phone numbers (the test ones).
class AiAgentFilter < ApplicationRecord
  include KzAuditable
  # The match counter changes with every caught message: not an edit to audit
  kz_audited screen: 'ai_agent_filters', label: ->(filter) { "#{filter.match_type} #{filter.pattern}".strip },
             fields: { except: [:hits] }

  MATCH_TYPES = %w[exact contains starts_with only_emoji sticker].freeze
  # Kinds that look at the shape of the message, not at a text
  SHAPE_TYPES = %w[only_emoji sticker].freeze
  SCOPES = %w[first any].freeze
  ACTIONS = %w[ignore close reply handoff reset].freeze
  # Created once per account, then edited or turned off like any other
  DEFAULTS = [
    { match_type: 'only_emoji', scope: 'first', filter_action: 'close' },
    { match_type: 'exact', pattern: 'ok', scope: 'first', filter_action: 'close' },
    { match_type: 'sticker', scope: 'first', filter_action: 'close' },
    { match_type: 'sticker', scope: 'any', filter_action: 'reply', reply_text: 'Recebi sua figurinha 😊 Como posso ajudar?' },
    { match_type: 'exact', pattern: '/sair', filter_action: 'close', active: false },
    { match_type: 'exact', pattern: '/limpar', filter_action: 'reset', active: false }
  ].freeze

  belongs_to :account

  before_validation :normalize

  validates :match_type, inclusion: { in: MATCH_TYPES }
  validates :scope, inclusion: { in: SCOPES }
  validates :filter_action, inclusion: { in: ACTIONS }
  validates :pattern, presence: true, length: { maximum: 200 }, unless: :shape_type?
  validates :reply_text, presence: true, length: { maximum: 1000 }, if: -> { filter_action == 'reply' }
  validate :inboxes_of_the_account

  scope :active, -> { where(active: true) }
  scope :ordered, -> { order(:id) }

  def self.create_defaults(account)
    DEFAULTS.each { |attributes| account.ai_agent_filters.create!(attributes) }
  end

  def shape_type?
    SHAPE_TYPES.include?(match_type)
  end

  private

  def normalize
    self.pattern = shape_type? ? '' : pattern.to_s.strip.downcase
    self.phones = Array(phones).map { |phone| phone.to_s.gsub(/\D/, '') }.compact_blank.uniq
    self.inbox_ids = Array(inbox_ids).map(&:to_i).select(&:positive?).uniq
  end

  def inboxes_of_the_account
    errors.add(:inbox_ids, :invalid) if inbox_ids.any? && account.inboxes.where(id: inbox_ids).count != inbox_ids.size
  end
end
