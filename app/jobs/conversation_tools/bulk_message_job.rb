# Sends one message of a bulk send, with the placeholders filled for its conversation,
# as an ordinary reply of the agent who sent it
class ConversationTools::BulkMessageJob < ApplicationJob
  queue_as :medium

  def perform(conversation_id, user_id, content)
    conversation = Conversation.find_by(id: conversation_id)
    user = User.find_by(id: user_id)
    return if conversation.nil? || user.nil? || !conversation.open? || !conversation.can_reply?

    text = ConversationTools::StandardMessageRenderer.new(conversation: conversation, user: user).render(content)
    Messages::MessageBuilder.new(user, conversation, { content: text }).perform
  end
end
