# Day 1 of each month: the quality audit of the month before, in every account that turned it on
# (and whose plan includes it)
class QualityAudit::MonthlyJob < ApplicationJob
  queue_as :scheduled_jobs

  def perform
    period = QualityAudit::Period.previous
    QualityAuditSetting.where(enabled: true).includes(:account).find_each do |setting|
      next unless setting.account.feature_enabled?('quality_audit')

      QualityAudit::Start.new(account: setting.account, period: period).perform
    rescue QualityAudit::Start::Error => e
      Rails.logger.warn("quality audit of account #{setting.account_id} not started: #{e.message}")
    end
  end
end
