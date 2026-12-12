# How conversations of a period were handled: only by the AI (the n8n agents, which answer as
# Chatwoot agent bots), by the AI and then a human, or only by humans; overall and for each
# bot. Private notes don't count as handling.
class Painel::AiHumanBuilder
  pattr_initialize [:conversations!]

  def perform
    {
      totals: split(conversations),
      bots: bot_rows
    }
  end

  private

  def split(scope)
    with_ai = scope.where(id: replies('AgentBot').select(:conversation_id))
    {
      ai_only: with_ai.where.not(id: human_replies).count,
      ai_only_resolved: with_ai.where.not(id: human_replies).resolved.count,
      ai_to_human: with_ai.where(id: human_replies).count,
      human_only: scope.where.not(id: replies('AgentBot').select(:conversation_id)).where(id: human_replies).count
    }
  end

  def bot_rows
    message_counts = replies('AgentBot').group(:sender_id).count
    bots = AgentBot.where(id: message_counts.keys).index_by(&:id)
    message_counts.map do |bot_id, messages|
      bot_conversations = conversations.where(id: replies('AgentBot').where(sender_id: bot_id).select(:conversation_id))
      split(bot_conversations).slice(:ai_only, :ai_only_resolved, :ai_to_human)
                              .merge(id: bot_id, name: bots[bot_id]&.name, messages: messages, conversations: bot_conversations.count)
    end.sort_by { |row| -row[:conversations] }
  end

  def human_replies
    replies('User').select(:conversation_id)
  end

  # Public replies sent to the customers of the period's conversations
  def replies(sender_type)
    Message.where(conversation_id: conversations.select(:id), message_type: :outgoing, private: false, sender_type: sender_type)
           .unscope(:order)
  end
end
