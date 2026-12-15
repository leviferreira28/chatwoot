# == Schema Information
#
# Table name: access_logs
#
#  id             :bigint           not null, primary key
#  email          :string           not null
#  failure_reason :string
#  login_method   :string           not null
#  remote_ip      :string
#  success        :boolean          default(FALSE), not null
#  user_agent     :string
#  created_at     :datetime         not null
#  user_id        :bigint
#
# Indexes
#
#  index_access_logs_on_created_at              (created_at)
#  index_access_logs_on_email_and_created_at    (email,created_at)
#  index_access_logs_on_user_id_and_created_at  (user_id,created_at)
#

# "Auditoria" › Acessos: every sign-in attempt to the dashboard, successful or not, with the
# method (password or SSO), the reason of a failure, the IP and the browser. Deleted after
# AuditEntry::RETENTION. An account sees the attempts of its own users.
class AccessLog < ApplicationRecord
  METHODS = %w[password sso].freeze
  FAILURE_REASONS = %w[bad_credentials not_confirmed captcha].freeze

  belongs_to :user, optional: true

  validates :email, presence: true
  validates :login_method, inclusion: { in: METHODS }
  validates :failure_reason, inclusion: { in: FAILURE_REASONS }, allow_nil: true

  scope :of_account, ->(account) { where(user_id: account.account_users.select(:user_id)) }

  # Filters of the "Acessos" screen; q is an IP or an e-mail
  def self.matching(filters)
    conditions = {}
    conditions[:user_id] = filters[:user_id] if filters[:user_id].present?
    conditions[:success] = filters[:success] == 'true' if filters[:success].present?
    conditions[:login_method] = filters[:login_method] if filters[:login_method].present?
    logs = where(conditions)
    return logs if filters[:q].blank?

    query = filters[:q].strip
    logs.where(remote_ip: query).or(logs.where(email: query.downcase))
  end

  def self.record!(email:, success:, login_method:, request:, failure_reason: nil)
    create!(
      email: email.to_s.strip.downcase.truncate(255), user: User.from_email(email.to_s.strip.downcase), success: success,
      login_method: login_method, failure_reason: failure_reason, remote_ip: request.remote_ip,
      user_agent: request.user_agent.to_s.truncate(255)
    )
  end
end
