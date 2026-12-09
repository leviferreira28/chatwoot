# == Schema Information
#
# Table name: smtp_settings
#
#  id           :bigint           not null, primary key
#  address      :string           not null
#  domain       :string
#  enabled      :boolean          default(TRUE), not null
#  password     :text
#  port         :integer          not null
#  security     :string           default("starttls"), not null
#  sender_email :string           not null
#  sender_name  :string
#  username     :string
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#

# The installation's outgoing mail server, set by a super admin in the dashboard. It sends
# password resets, invitations, account sign-ups and system notices. Without one, the
# SMTP_* and MAILER_SENDER_EMAIL variables apply.
class SmtpSetting < ApplicationRecord
  SECURITY_OPTIONS = %w[starttls ssl none].freeze
  DEFAULT_SENDER = 'Chatwoot <accounts@chatwoot.com>'.freeze
  TIMEOUT_SECONDS = 15

  encrypts :password

  validates :address, presence: true, length: { maximum: 255 }
  validates :port, numericality: { only_integer: true, in: 1..65_535 }
  validates :security, inclusion: { in: SECURITY_OPTIONS }
  validates :sender_email, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :sender_name, length: { maximum: 100 }
  validate :single_setting, on: :create

  def self.active
    find_by(enabled: true)
  end

  # "Name <email>" used as the From of system mail
  def self.sender_address
    active&.from_address || ENV.fetch('MAILER_SENDER_EMAIL', DEFAULT_SENDER)
  end

  def from_address
    address = Mail::Address.new(sender_email)
    address.display_name = sender_name if sender_name.present?
    address.format
  end

  def delivery_options
    options = {
      address: address, port: port, domain: domain.presence,
      enable_starttls_auto: security == 'starttls', ssl: security == 'ssl',
      open_timeout: TIMEOUT_SECONDS, read_timeout: TIMEOUT_SECONDS
    }
    options.merge!(user_name: username, password: password, authentication: :login) if username.present?
    options.compact
  end

  private

  def single_setting
    errors.add(:base, I18n.t('smtp_settings.errors.already_exists')) if SmtpSetting.exists?
  end
end
