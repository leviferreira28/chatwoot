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

# Which credential and model an account's AI feature uses (Settings › IA). Without one the
# feature stays off.
class AiFeatureSetting < ApplicationRecord
  include Rails.application.routes.url_helpers

  FEATURES = %w[template_writer copilot].freeze
  # The assistant's face and name in the panels (the KzNet mascot)
  ALLOWED_AVATAR_TYPES = %w[image/png image/jpeg image/webp image/gif].freeze
  MAX_AVATAR_SIZE = 2.megabytes
  MAX_NAME_LENGTH = 40

  belongs_to :account
  belongs_to :credential
  has_one_attached :avatar

  validates :feature, inclusion: { in: FEATURES }, uniqueness: { scope: :account_id }
  validates :instructions, length: { maximum: 8000 }
  validate :credential_available
  validate :acceptable_avatar
  validate :acceptable_assistant_name

  # The assistant's tools the administrator switched off (Settings › IA)
  def disabled_tools
    Array(settings['disabled_tools'])
  end

  def assistant_name
    settings['assistant_name'].presence
  end

  def avatar_url
    avatar.attached? ? rails_storage_proxy_path(avatar) : nil
  end

  # The model to ask: the one chosen here, otherwise the credential's default
  def model_to_use
    model.presence || credential.default_model
  end

  private

  def acceptable_avatar
    return unless avatar.attached? && avatar.changed?

    errors.add(:avatar, I18n.t('assistant.errors.avatar_too_big')) if avatar.byte_size > MAX_AVATAR_SIZE
    errors.add(:avatar, I18n.t('assistant.errors.avatar_type')) unless ALLOWED_AVATAR_TYPES.include?(avatar.content_type)
  end

  def acceptable_assistant_name
    errors.add(:base, I18n.t('assistant.errors.name_too_long')) if assistant_name.to_s.length > MAX_NAME_LENGTH
  end

  def credential_available
    return if credential.nil?
    return errors.add(:credential, :invalid) unless Credential.available_to(account).exists?(id: credential_id)

    errors.add(:credential, :invalid) unless Credential::AI_PROVIDERS.include?(credential.provider)
  end
end
