# == Schema Information
#
# Table name: ai_agents
#
#  id                  :bigint           not null, primary key
#  active              :boolean          default(TRUE), not null
#  fallbacks           :jsonb            not null
#  followup            :jsonb            not null
#  handoff_description :text             default(""), not null
#  internal_base       :text             default(""), not null
#  model               :string
#  name                :string           not null
#  prompt              :text             default(""), not null
#  reasoning_effort    :string           default("low"), not null
#  role                :string           not null
#  tools               :string           default([]), not null, is an Array
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#  account_id          :bigint           not null
#  credential_id       :bigint
#  default_reason_id   :bigint
#
# Indexes
#
#  index_ai_agents_on_account_id_and_name  (account_id,name) UNIQUE
#  index_ai_agents_on_credential_id        (credential_id)
#  index_ai_agents_on_default_reason_id    (default_reason_id)
#

# An AI agent of the account (Inteligência artificial › Agentes): the name the customer sees,
# its role (triagem, comercial, suporte...), when the others hand over to it, its own prompt
# and internal base, the tools it may call and the AI model it answers with, plus up to
# MAX_FALLBACKS fallbacks in order (another credential and model each, such as Gemini or
# DeepSeek), tried when the one before fails. The rules every
# agent shares come from the system block (AiAgents::PromptBuilder), never from its prompt.
class AiAgent < ApplicationRecord
  include KzAuditable
  # The photo on its messages in the conversation; without one, the initial of its name
  include Avatarable
  # "Retomar conversa parada": the AI picks up a conversation the customer stopped answering
  include AiAgentFollowup
  kz_audited screen: 'ai_agents', label: :name

  MAX_PROMPT = 100_000
  MAX_INTERNAL_BASE = 150_000
  MAX_FALLBACKS = 3
  # How much an OpenAI model thinks before answering; the other providers ignore it
  REASONING_EFFORTS = %w[none low medium high].freeze

  belongs_to :account
  belongs_to :credential, optional: true
  belongs_to :default_reason, class_name: 'ServiceReason', optional: true
  has_many :ai_agent_inboxes, dependent: :destroy

  before_validation :normalize, :normalize_fallbacks

  validates :name, presence: true, length: { maximum: 60 }, uniqueness: { scope: :account_id }
  validates :role, presence: true, length: { maximum: 40 }, format: { with: /\A[a-z0-9_]+\z/ }
  validates :handoff_description, length: { maximum: 1000 }
  validates :prompt, length: { maximum: MAX_PROMPT }
  validates :internal_base, length: { maximum: MAX_INTERNAL_BASE }
  validates :model, length: { maximum: 100 }
  validates :reasoning_effort, inclusion: { in: REASONING_EFFORTS }
  validate :known_tools
  validate :credential_of_the_account
  validate :reason_of_the_account
  validate :valid_fallbacks

  scope :ordered, -> { order(:name) }
  scope :active, -> { where(active: true) }

  # The model to ask: the one chosen here, otherwise the credential's default
  def model_to_use
    model.presence || credential&.default_model
  end

  # The [credential, model] pairs to try, in order: the main one, then each fallback
  def attempts
    main = credential ? [[credential, model_to_use]] : []
    main + fallbacks.filter_map do |fallback|
      fallback_credential = account_credentials.find_by(id: fallback['credential_id'])
      [fallback_credential, fallback['model'].presence || fallback_credential.default_model] if fallback_credential
    end
  end

  private

  def account_credentials
    Credential.available_to(account).ai
  end

  def normalize
    self.name = name.to_s.strip
    self.role = role.to_s.strip.downcase.tr(' -', '__')
    self.tools = Array(tools).map(&:to_s).compact_blank.uniq
  end

  def normalize_fallbacks
    items = Array(fallbacks).map { |item| { 'credential_id' => item['credential_id'].to_i, 'model' => item['model'].to_s.strip } }
    self.fallbacks = items.reject { |item| item['credential_id'].zero? }
  end

  def known_tools
    unknown = tools - AgentTools::Registry.names
    errors.add(:tools, :inclusion) if unknown.any?
  end

  def credential_of_the_account
    errors.add(:credential, :invalid) if credential_id.present? && !account_credentials.exists?(id: credential_id)
  end

  def valid_fallbacks
    return errors.add(:fallbacks, :too_long, count: MAX_FALLBACKS) if fallbacks.size > MAX_FALLBACKS

    ids = fallbacks.pluck('credential_id')
    errors.add(:fallbacks, :invalid) if account_credentials.where(id: ids).count != ids.uniq.size
  end

  def reason_of_the_account
    errors.add(:default_reason, :invalid) if default_reason_id.present? && default_reason&.account_id != account_id
  end
end
