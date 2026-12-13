# Deletes audit entries and sign-in records older than AuditEntry::RETENTION (365 days), as Opa!
# Suite does; whoever needs them longer exports them first.
class AuditRetentionJob < ApplicationJob
  queue_as :scheduled_jobs

  BATCH_SIZE = 5000

  def perform
    cutoff = AuditEntry::RETENTION.ago
    AuditEntry.where(created_at: ...cutoff).in_batches(of: BATCH_SIZE).delete_all
    AccessLog.where(created_at: ...cutoff).in_batches(of: BATCH_SIZE).delete_all
  end
end
