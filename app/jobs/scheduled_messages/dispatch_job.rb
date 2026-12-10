# Every minute: sends the scheduled messages that are due. Each row is claimed with a lock
# so a slow run and the next one never send the same message twice.
class ScheduledMessages::DispatchJob < ApplicationJob
  queue_as :scheduled_jobs

  BATCH_SIZE = 200

  def perform
    ScheduledMessage.due.order(:send_at).limit(BATCH_SIZE).pluck(:id).each do |id|
      ScheduledMessage.transaction do
        scheduled = ScheduledMessage.lock('FOR UPDATE SKIP LOCKED').find_by(id: id, status: :pending)
        ConversationTools::ScheduledDispatchService.new(scheduled_message: scheduled).perform if scheduled
      end
    end
  end
end
