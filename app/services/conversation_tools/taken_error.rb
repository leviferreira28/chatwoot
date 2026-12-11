# The customer is already being served by another agent: the agent who tried to start the
# conversation is told who, to talk to them instead of taking over (409)
class ConversationTools::TakenError < ConversationTools::Error
  attr_reader :conversation

  def initialize(conversation)
    @conversation = conversation
    super(I18n.t('errors.conversation_tools.taken', agent: conversation.assignee.available_name, id: conversation.display_id))
  end
end
