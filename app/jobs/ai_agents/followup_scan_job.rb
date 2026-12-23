# Every few minutes (config/schedule.yml): the conversations an AI may have to pick up again
# ("Retomar conversa parada", AiAgent#followup_settings), in the accounts with an agent that does
# it. Each one is checked on its own (AiAgents::FollowupJob); only the due ones get a message.
class AiAgents::FollowupScanJob < ApplicationJob
  queue_as :scheduled_jobs

  # Older than this the customer can no longer be written to on the official WhatsApp
  LOOKBACK = AiAgents::Followup::CUSTOMER_WINDOW
  PER_ACCOUNT = 500

  def perform
    AiAgent.active.select(&:followup_on?).map(&:account_id).uniq.each do |account_id|
      stopped_conversations(account_id).each { |conversation_id| AiAgents::FollowupJob.perform_later(conversation_id) }
    end
  end

  private

  def stopped_conversations(account_id)
    inbox_ids = AiAgentInbox.where(account_id: account_id).select(:inbox_id)
    Conversation.where(account_id: account_id, inbox_id: inbox_ids, assignee_id: nil, status: %i[open pending])
                .where(last_activity_at: LOOKBACK.ago..AiAgentFollowup::FOLLOWUP_MINUTES.min.minutes.ago)
                .limit(PER_ACCOUNT).pluck(:id)
  end
end
