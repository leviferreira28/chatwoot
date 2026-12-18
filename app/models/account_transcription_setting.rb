# == Schema Information
#
# Table name: account_transcription_settings
#
#  id                  :bigint           not null, primary key
#  api_key             :text
#  base_url            :string
#  enabled             :boolean          default(FALSE), not null
#  language            :string           default("pt"), not null
#  model               :string           default("whisper-large-v3"), not null
#  provider            :string           default("groq"), not null
#  transcribe_incoming :boolean          default(TRUE), not null
#  transcribe_outgoing :boolean          default(FALSE), not null
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#  account_id          :bigint           not null
#
# Indexes
#
#  index_account_transcription_settings_on_account_id  (account_id) UNIQUE
#

# Audio transcription, turned on by the account administrator for the customers' audios,
# the agents' audios or both, with the service the account picks: GroqCloud, OpenAI,
# ElevenLabs or a server that speaks the OpenAI API (a self-hosted Whisper, for example).
class AccountTranscriptionSetting < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'transcription', label: ->(_record) { 'Transcrição' }

  COMPATIBLE = 'openai_compatible'.freeze
  # The models each service offers; a compatible server takes the model name typed in
  MODELS = {
    'groq' => %w[whisper-large-v3 whisper-large-v3-turbo],
    'openai' => %w[gpt-transcribe],
    'elevenlabs' => %w[scribe_v2 scribe_v3],
    COMPATIBLE => []
  }.freeze
  PROVIDERS = MODELS.keys.freeze
  BASE_URLS = {
    'groq' => 'https://api.groq.com/openai/v1',
    'openai' => 'https://api.openai.com/v1'
  }.freeze
  # Blank lets the service detect the language
  LANGUAGES = ['pt', 'en', 'es', ''].freeze

  belongs_to :account

  encrypts :api_key

  validates :account_id, uniqueness: true
  validates :provider, inclusion: { in: PROVIDERS }
  validates :model, presence: true
  validates :model, inclusion: { in: ->(setting) { MODELS.fetch(setting.provider, []) } }, unless: :compatible?
  validates :base_url, presence: true, format: { with: %r{\Ahttps?://}i }, if: :compatible?
  validates :language, inclusion: { in: LANGUAGES }
  validates :api_key, presence: true, if: :enabled?
  validate :new_key_for_new_provider, if: -> { persisted? && provider_changed? }

  def transcribes?(message)
    return false unless enabled? && api_key.present?

    message.incoming? ? transcribe_incoming? : transcribe_outgoing?
  end

  def compatible?
    provider == COMPATIBLE
  end

  # Where the OpenAI-style services take the audio
  def endpoint
    compatible? ? base_url.to_s.chomp('/') : BASE_URLS.fetch(provider)
  end

  def client
    if provider == 'elevenlabs'
      AudioTranscriptions::ElevenlabsClient.new(setting: self)
    else
      AudioTranscriptions::OpenaiClient.new(setting: self)
    end
  end

  private

  # The key saved belongs to the old service
  def new_key_for_new_provider
    errors.add(:api_key, :blank) if api_key.present? && !api_key_changed?
  end
end
