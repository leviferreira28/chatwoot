# == Schema Information
#
# Table name: credentials
#
#  id            :bigint           not null, primary key
#  api_key       :text             not null
#  base_url      :string
#  default_model :string
#  name          :string           not null
#  provider      :string           not null
#  settings      :jsonb            not null
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  account_id    :bigint
#
# Indexes
#
#  index_credentials_on_account_id  (account_id)
#

# An API key for an outside service. With an account it is that account's own (Settings ›
# Credenciais); without one it is global (Super Admin › Credenciais) and serves the accounts
# the Super Admin picks, or the system itself (ElevenLabs for the spoken tour).
class Credential < ApplicationRecord
  AI_PROVIDERS = %w[openai groq anthropic gemini deepseek openai_compatible].freeze
  # token: any other key, sent as given (MCP servers such as n8n's, other APIs)
  # zapsign: contracts for signature (ZapSign API token)
  PROVIDERS = (AI_PROVIDERS + %w[elevenlabs token zapsign]).freeze
  # Where each provider's OpenAI-style API lives; openai_compatible gives its own base_url
  BASE_URLS = {
    'openai' => 'https://api.openai.com/v1',
    'groq' => 'https://api.groq.com/openai/v1',
    'anthropic' => 'https://api.anthropic.com/v1',
    # Gemini through Google's OpenAI-compatible API, with the key as a Bearer token
    'gemini' => 'https://generativelanguage.googleapis.com/v1beta/openai',
    'deepseek' => 'https://api.deepseek.com/v1',
    'elevenlabs' => 'https://api.elevenlabs.io/v1',
    'zapsign' => 'https://api.zapsign.com.br/api/v1'
  }.freeze

  encrypts :api_key if Chatwoot.encryption_configured?
  # ElevenLabs: the voice that speaks the tour
  store_accessor :settings, :voice_id

  belongs_to :account, optional: true
  has_many :credential_accounts, dependent: :destroy
  has_many :shared_accounts, through: :credential_accounts, source: :account
  has_many :ai_feature_settings, dependent: :destroy
  has_many :ai_agents, dependent: :nullify

  validates :name, :api_key, presence: true
  validates :provider, inclusion: { in: PROVIDERS }
  validates :base_url, presence: true, if: -> { provider == 'openai_compatible' }

  scope :global, -> { where(account_id: nil) }
  scope :ai, -> { where(provider: AI_PROVIDERS) }

  # The account's own credentials and the global ones shared with it
  def self.available_to(account)
    where(account_id: account.id).or(global.where(id: CredentialAccount.where(account_id: account.id).select(:credential_id)))
  end

  def global?
    account_id.nil?
  end

  def endpoint
    base_url.presence || BASE_URLS[provider]
  end

  # Shown instead of the key once it is saved: "sk-p…a1b2"
  def masked_key
    key = api_key.to_s
    key.length > 10 ? "#{key.first(4)}…#{key.last(4)}" : '••••'
  end
end
