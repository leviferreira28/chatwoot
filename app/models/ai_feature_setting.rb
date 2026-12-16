# == Schema Information
#
# Table name: ai_feature_settings
#
#  id            :bigint           not null, primary key
#  feature       :string           not null
#  model         :string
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
  FEATURES = %w[template_writer copilot].freeze

  belongs_to :account
  belongs_to :credential

  validates :feature, inclusion: { in: FEATURES }, uniqueness: { scope: :account_id }
  validate :credential_available

  # The model to ask: the one chosen here, otherwise the credential's default
  def model_to_use
    model.presence || credential.default_model
  end

  private

  def credential_available
    return if credential.nil?
    return errors.add(:credential, :invalid) unless Credential.available_to(account).exists?(id: credential_id)

    errors.add(:credential, :invalid) unless Credential::AI_PROVIDERS.include?(credential.provider)
  end
end
