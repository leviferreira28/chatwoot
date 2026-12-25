# Audits one conversation of a run. An AI provider error is tried again twice, a minute apart;
# then the conversation is left out of the averages, marked as failed with the reason.
class QualityAudit::ItemJob < ApplicationJob
  queue_as :low

  ATTEMPTS = 3

  def perform(item_id)
    item = QualityAuditItem.find_by(id: item_id)
    return if item.nil? || item.status != 'pending'

    audit(item)
    QualityAudit::Finish.new(item.run).perform
  end

  private

  def audit(item)
    return fail_item(item, I18n.t('quality_audit.errors.missing_conversation')) if item.conversation.nil? || item.user.nil?

    QualityAudit::Review.new(item, QualityAuditSetting.for(item.run.account)).perform
  rescue Credentials::ChatCompletion::Error, QualityAudit::Review::Error => e
    return retry_job(wait: 1.minute) if executions < ATTEMPTS

    fail_item(item, e.message)
  end

  def fail_item(item, reason)
    item.update!(status: 'failed', error: reason.to_s.truncate(250))
  end
end
