# Ends the support accesses whose hour is over: the Super Admin leaves the account
class SupportAccess::ExpireJob < ApplicationJob
  queue_as :scheduled_jobs

  def perform
    AccountUser.support_expired.find_each do |account_user|
      account_user.destroy!
      Rails.logger.info("[SUPPORT_ACCESS] expired account_id=#{account_user.account_id} super_admin_id=#{account_user.user_id}")
    end
  end
end
