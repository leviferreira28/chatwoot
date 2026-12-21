# Runs the AI's turn for a conversation. Scheduled a few seconds (Ferramentas › Regras gerais) after each customer
# message: only the job of the latest message runs, so messages sent in a row get one
# answer. One turn at a time per conversation; an audio still being transcribed is waited
# for a little.
class AiAgents::ReplyJob < ApplicationJob
  queue_as :default

  RETRY_WAIT = 5.seconds
  # Up to 30 s for an audio transcription or a video being described (MediaAnalysis)
  MAX_WAITS = 6
  # Longer than a turn with tools and fallbacks can take
  LOCK_SECONDS = 180
  LOCK_KEY = 'ai_agents:turn:%<id>d'.freeze

  def perform(conversation_id, message_id, waits = 0)
    conversation = Conversation.find_by(id: conversation_id)
    return if conversation.nil? || latest_incoming_id(conversation) != message_id

    I18n.with_locale(conversation.account.locale) { run(conversation, message_id, waits) }
  end

  private

  def run(conversation, message_id, waits)
    # The last reply is still going out balloon by balloon: this turn comes after it
    return self.class.set(wait: RETRY_WAIT).perform_later(conversation.id, message_id, waits) if AiAgents::Delivery.sending?(conversation)

    turn = AiAgents::Turn.new(conversation: conversation)
    return retry_later(conversation, message_id, waits) if waits < MAX_WAITS && turn.waiting_transcription?

    ran = Redis::LockManager.new.with_lock(format(LOCK_KEY, id: conversation.id), LOCK_SECONDS) { turn.perform }
    retry_later(conversation, message_id, waits) unless ran || waits >= MAX_WAITS
  end

  def retry_later(conversation, message_id, waits)
    self.class.set(wait: RETRY_WAIT).perform_later(conversation.id, message_id, waits + 1)
  end

  def latest_incoming_id(conversation)
    conversation.messages.where(message_type: :incoming, private: false).maximum(:id)
  end
end
