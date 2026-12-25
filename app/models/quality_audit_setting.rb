# == Schema Information
#
# Table name: quality_audit_settings
#
#  id                :bigint           not null, primary key
#  ai_model          :string
#  company_rules     :text
#  enabled           :boolean          default(FALSE), not null
#  excluded_user_ids :bigint           default([]), not null, is an Array
#  min_replies       :integer          default(4), not null
#  recipients        :string
#  sample_size       :integer          default(30), not null
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  account_id        :bigint           not null
#  credential_id     :bigint
#

# The account's monthly quality audit (Relatórios › Auditoria): on or off, the AI credential and
# model that audit, how many conversations per agent and with how many of their replies at
# least, who is left out, who gets the reports by e-mail and the company's own rules.
class QualityAuditSetting < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'quality_audit', label: ->(_record) { I18n.t('quality_audit.audit_label') },
             fields: { only: %w[enabled credential_id ai_model sample_size min_replies excluded_user_ids recipients company_rules] }

  SAMPLE_SIZES = 1..100
  MIN_REPLIES = 1..50
  MAX_RECIPIENTS = 5
  MAX_RULES_LENGTH = 4000

  belongs_to :account

  validates :account_id, uniqueness: true
  validates :sample_size, inclusion: { in: SAMPLE_SIZES }
  validates :min_replies, inclusion: { in: MIN_REPLIES }
  validates :ai_model, length: { maximum: 100 }
  validates :company_rules, length: { maximum: MAX_RULES_LENGTH }
  validate :credential_available
  validate :recipients_valid
  validate :credential_when_enabled

  def self.for(account)
    find_or_initialize_by(account: account)
  end

  # The account's (or a global one shared with it) AI credential, or nil
  def credential
    return if credential_id.blank?

    Credential.available_to(account).find_by(id: credential_id, provider: Credential::AI_PROVIDERS)
  end

  def model_name_for_audit
    ai_model.presence || credential&.default_model
  end

  def recipient_list
    recipients.to_s.split(/[,;\s]+/).map(&:strip).compact_blank.uniq
  end

  private

  def credential_available
    errors.add(:credential_id, :invalid) if credential_id.present? && credential.nil?
  end

  # The monthly run needs the credential and a model (typed, or the credential's default)
  def credential_when_enabled
    return unless enabled

    errors.add(:credential_id, :blank) if credential.nil?
    errors.add(:ai_model, :blank) if credential && model_name_for_audit.blank?
  end

  def recipients_valid
    list = recipient_list
    return errors.add(:recipients, :too_long, count: MAX_RECIPIENTS) if list.size > MAX_RECIPIENTS

    errors.add(:recipients, :invalid) unless list.all? { |email| email.match?(URI::MailTo::EMAIL_REGEXP) }
  end
end
