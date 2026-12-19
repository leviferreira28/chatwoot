# KzChat AI agents: each new message may start or stop the AI in its conversation, and a
# resolved conversation starts over on the next contact
class AiAgentListener < BaseListener
  def message_created(event)
    AiAgents::Intake.new(extract_message_and_account(event)[0]).perform
  end

  def conversation_resolved(event)
    conversation = extract_conversation_and_account(event)[0]
    state = AgentConversationState.find_by(conversation: conversation)
    AiAgents::Session.new(conversation).reset! if state&.data&.key?(AiAgents::Session::KEY)
  end
end
