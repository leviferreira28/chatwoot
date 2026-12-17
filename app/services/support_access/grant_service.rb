# "Acessar como suporte" (Super Admin › Contas): the Super Admin enters the account as an
# administrator for an hour, taking no conversations or calls, and the account becomes the
# one the dashboard opens. A Super Admin who is already a member keeps their membership.
class SupportAccess::GrantService
  pattr_initialize [:account!, :super_admin!, :ip!]

  def perform
    account_user = account.account_users.find_or_initialize_by(user: super_admin)
    if account_user.persisted? && !account_user.support?
      account_user.update!(active_at: Time.current)
    else
      account_user.update!(support_attributes)
      log('started', account_user)
    end
    account_user
  end

  private

  def support_attributes
    {
      role: :administrator, accepts_conversations: false, accepts_calls: false, availability: :offline,
      support_expires_at: AccountUserSupport::SUPPORT_DURATION.from_now, active_at: Time.current
    }
  end

  def log(event, account_user)
    Rails.logger.info(
      "[SUPPORT_ACCESS] #{event} account_id=#{account.id} super_admin_id=#{super_admin.id} " \
      "super_admin_email=#{super_admin.email} ip=#{ip} expires_at=#{account_user.support_expires_at.iso8601}"
    )
  end
end
