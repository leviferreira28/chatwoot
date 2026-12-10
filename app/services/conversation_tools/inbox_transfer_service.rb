# Moves a conversation to another inbox (another number or channel) with the same contact
# and its history, and leaves a note of the move in the conversation
class ConversationTools::InboxTransferService
  pattr_initialize [:conversation!, :inbox!, :user!]

  def perform
    raise ConversationTools::Error, I18n.t('errors.conversation_tools.same_inbox') if inbox.id == conversation.inbox_id

    ConversationTools::InboxAccess.new(user: user, inbox: inbox).ensure!
    contact_inbox = ConversationTools::ContactInboxFinder.new(contact: conversation.contact, inbox: inbox).perform
    previous_inbox = conversation.inbox

    Conversation.transaction do
      conversation.update!(inbox: inbox, contact_inbox: contact_inbox)
      # One query for the whole history; the messages only change inbox, so no callbacks or validations are needed
      conversation.messages.update_all(inbox_id: inbox.id) # rubocop:disable Rails/SkipsModelValidations
    end
    add_activity(previous_inbox)
    conversation
  end

  private

  def add_activity(previous_inbox)
    conversation.messages.create!(
      account_id: conversation.account_id, inbox: inbox, message_type: :activity,
      content: I18n.t('conversations.activity.inbox_transfer', from: previous_inbox.name, to: inbox.name, user: user.name)
    )
  end
end
