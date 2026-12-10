# Sends one scheduled message as an outgoing message of its author
class ConversationTools::ScheduledDispatchService
  pattr_initialize [:scheduled_message!]

  def perform
    message = scheduled_message.conversation.messages.create!(
      account_id: scheduled_message.account_id, inbox_id: scheduled_message.conversation.inbox_id,
      message_type: :outgoing, sender: scheduled_message.user, content: scheduled_message.content,
      content_attributes: { 'scheduled_message_id' => scheduled_message.id }
    )
    scheduled_message.update!(status: :sent, message_id: message.id)
  rescue ActiveRecord::RecordInvalid => e
    scheduled_message.update!(status: :failed, error: e.message.truncate(255))
  end
end
