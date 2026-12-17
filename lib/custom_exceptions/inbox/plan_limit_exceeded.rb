# frozen_string_literal: true

# KzNet: the account's plan allows no more channels of this kind (KzPlan#inbox_limits)
class CustomExceptions::Inbox::PlanLimitExceeded < CustomExceptions::Inbox::LimitExceeded
  def message
    I18n.t('kz_plans.errors.inbox_limit')
  end

  def to_hash
    { error: message, message: message }
  end
end
