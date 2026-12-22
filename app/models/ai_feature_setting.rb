# == Schema Information
#
# Table name: ai_feature_settings
#
#  id            :bigint           not null, primary key
#  feature       :string           not null
#  instructions  :text
#  model         :string
#  settings      :jsonb            not null
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  account_id    :bigint           not null
#  credential_id :bigint           not null
#
# Indexes
#
#  index_ai_feature_settings_on_account_id_and_feature  (account_id,feature) UNIQUE
#  index_ai_feature_settings_on_credential_id            (credential_id)
#

# Which credential and model an account's AI feature uses (Inteligência artificial › Assistente e recursos). Without one the
# feature stays off. Media analysis (customer images, PDFs and videos described for the AI
# agents and the team) goes through Gemini, which reads all three, or OpenAI, which reads images
# and PDFs (videos then go to a Gemini reserve). A reserve credential and model (settings
# "fallback") answer when the main one fails.
class AiFeatureSetting < ApplicationRecord
  FEATURES = %w[template_writer copilot media_analysis].freeze
  MEDIA_FEATURE = 'media_analysis'.freeze
  MEDIA_TYPES = %w[image pdf video].freeze
  MEDIA_PROVIDERS = %w[gemini openai].freeze
  # What each media provider reads
  MEDIA_READS = { 'gemini' => %w[image pdf video], 'openai' => %w[image pdf] }.freeze
  # The assistant's name in the panels (its picture is the KzNet mascot, K-Zé)
  MAX_NAME_LENGTH = 40

  belongs_to :account
  belongs_to :credential

  validates :feature, inclusion: { in: FEATURES }, uniqueness: { scope: :account_id }
  validates :instructions, length: { maximum: 8000 }
  validate :credential_available
  validate :acceptable_assistant_name
  validate :media_provider, if: -> { feature == MEDIA_FEATURE }
  validate :fallback_available

  # The assistant's tools the administrator switched off (Inteligência artificial › Assistente e recursos)
  def disabled_tools
    Array(settings['disabled_tools'])
  end

  def assistant_name
    settings['assistant_name'].presence
  end

  # The kinds of media analysed (all of them until the administrator turns one off)
  def media_types
    settings.key?('media_types') ? Array(settings['media_types']) & MEDIA_TYPES : MEDIA_TYPES
  end

  # The model to ask: the one chosen here, otherwise the credential's default
  def model_to_use
    model.presence || credential.default_model
  end

  def fallback_credential
    return if settings.dig('fallback', 'credential_id').blank?

    @fallback_credential ||= Credential.available_to(account).find_by(id: settings.dig('fallback', 'credential_id'))
  end

  # The [credential, model] pairs to try, in order: the main one, then the reserve
  def attempts
    main = [[credential, model_to_use]]
    return main unless fallback_credential

    main + [[fallback_credential, settings.dig('fallback', 'model').presence || fallback_credential.default_model]]
  end

  # Runs the block with the main credential and model; when it raises one of the errors, warns
  # the administrators and runs it again with the reserve. The reserve's failure is raised.
  # usable: only the credentials that can do this job (e.g. media analysis of a video); none, nil
  def with_reserve(*errors, usable: nil)
    tries = usable_attempts(usable)
    return if tries.empty?

    tries.each_with_index do |(attempt_credential, attempt_model), index|
      return yield(attempt_credential, attempt_model)
    rescue *errors => e
      AiFeatures::FailureAlert.new(setting: self, model: attempt_model, error: e.message).perform if index.zero?
      raise if index == tries.size - 1
    end
  end

  private

  def usable_attempts(usable)
    return attempts unless usable

    attempts.select { |attempt_credential, _model| usable.call(attempt_credential) }
  end

  def fallback_available
    return if settings.dig('fallback', 'credential_id').blank?

    reserve = fallback_credential
    valid = reserve && Credential::AI_PROVIDERS.include?(reserve.provider) && (feature != MEDIA_FEATURE || MEDIA_PROVIDERS.include?(reserve.provider))
    errors.add(:credential, :invalid) unless valid
  end

  def acceptable_assistant_name
    errors.add(:base, I18n.t('assistant.errors.name_too_long')) if assistant_name.to_s.length > MAX_NAME_LENGTH
  end

  def media_provider
    errors.add(:credential, :invalid) unless MEDIA_PROVIDERS.include?(credential&.provider)
  end

  def credential_available
    return if credential.nil?
    return errors.add(:credential, :invalid) unless Credential.available_to(account).exists?(id: credential_id)

    errors.add(:credential, :invalid) unless Credential::AI_PROVIDERS.include?(credential.provider)
  end
end
