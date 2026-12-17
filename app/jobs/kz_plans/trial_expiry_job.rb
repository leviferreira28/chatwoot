# Suspends the accounts whose free trial is over; the Super Admin releases them (Contas ›
# Plano › Liberar conta) once the customer pays
class KzPlans::TrialExpiryJob < ApplicationJob
  queue_as :scheduled_jobs

  def perform
    Account.active.where(trial_ends_at: ...Time.current).find_each do |account|
      account.update!(status: :suspended)
      Rails.logger.info("[KZ_PLANS] trial over, account suspended account_id=#{account.id}")
    end
  end
end
