# "Retomar conversa parada" for one conversation (AiAgents::Followup), with the agent holding it
# now. Never at the same time as an AI turn of the conversation, nor while a reply is going out.
class AiAgents::FollowupJob < ApplicationJob
  queue_as :default

  def perform(conversation_id)
    conversation = Conversation.find_by(id: conversation_id)
    return if conversation.nil? || AiAgents::Delivery.sending?(conversation)

    agent = AiAgents::Session.new(conversation).agent
    return unless agent&.followup_on?

    I18n.with_locale(conversation.account.locale) do
      Redis::LockManager.new.with_lock(format(AiAgents::ReplyJob::LOCK_KEY, id: conversation.id), AiAgents::ReplyJob::LOCK_SECONDS) do
        AiAgents::Followup.new(conversation: conversation, agent: agent).perform
      end
    end
  end
end
