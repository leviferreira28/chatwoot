# Starts the month's quality audit of an account: draws the conversations (QualityAudit::Sampler)
# and queues one audit per conversation, spaced so the AI provider isn't flooded. Running a
# month again starts it over (the same conversations are drawn); a running month is refused.
class QualityAudit::Start
  class Error < StandardError; end

  SPACING_SECONDS = 3

  pattr_initialize [:account!, :period!]

  def perform
    setting = QualityAuditSetting.for(account)
    raise Error, I18n.t('quality_audit.errors.no_credential') if setting.credential.nil? || setting.model_name_for_audit.blank?

    run = fresh_run
    QualityAudit::Sampler.new(run: run, setting: setting, period: period).perform
    queue(run)
    run
  end

  private

  def fresh_run
    run = account.quality_audit_runs.find_or_initialize_by(kind: 'agents', period_start: period.first_day)
    raise Error, I18n.t('quality_audit.errors.running') if run.persisted? && run.running? && run.updated_at > 1.day.ago

    run.items.delete_all
    run.report.purge if run.report.attached?
    run.update!(period_end: period.last_day, status: 'running', items_count: 0, finished_at: nil, report_sent_at: nil, error: nil)
    run
  end

  def queue(run)
    return QualityAudit::Finish.new(run).perform if run.items_count.zero?

    run.items.order(:id).pluck(:id).each_with_index do |item_id, index|
      QualityAudit::ItemJob.set(wait: (index * SPACING_SECONDS).seconds).perform_later(item_id)
    end
  end
end
