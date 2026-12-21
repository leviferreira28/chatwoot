# Decides, for each new message, whether the AI answers the conversation: a customer message
# in a channel with an active entry agent, in a conversation no person took, starts or keeps
# the AI session and schedules its turn a little later (to gather messages sent in a row). A
# message a person sends to the customer takes the conversation away from the AI. Messages
# from the team never start a turn.
class AiAgents::Intake
  # Someone answered the customer this recently: the conversation is people's, the AI stays out
  HUMAN_WINDOW = 24.hours

  pattr_initialize :message

  def perform
    return if message.private? || entry_agent.nil?

    if message.incoming?
      customer_message
    elsif message.outgoing? && message.sender_type == 'User'
      session.stop! if session.active?
    end
  end

  private

  def conversation
    message.conversation
  end

  def session
    @session ||= AiAgents::Session.new(conversation)
  end

  def entry_agent
    agent = message.inbox.ai_agent_inbox&.ai_agent
    agent if agent&.active?
  end

  def customer_message
    return if conversation.assignee_id.present?
    return hand_to_people unless session.active? || start

    wait = AgentToolSetting.for(conversation.account).number('espera_juntar_segundos').seconds
    AiAgents::ReplyJob.set(wait: wait).perform_later(conversation.id, message.id)
  end

  def start
    return false unless session.fresh? && !recently_answered_by_people?

    session.start!(entry_agent)
    conversation.update!(status: :pending) if conversation.open?
    true
  end

  # The conversation started pending because the channel has an AI agent, but the AI stays
  # out of it: back to the people's queue
  def hand_to_people
    conversation.update!(status: :open) if conversation.pending?
  end

  def recently_answered_by_people?
    conversation.messages.where(message_type: :outgoing, private: false, sender_type: 'User')
                .exists?(['created_at > ?', HUMAN_WINDOW.ago])
  end
end
