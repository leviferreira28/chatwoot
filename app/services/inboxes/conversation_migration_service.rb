# Moves conversations to another inbox of the same WhatsApp number ("Transferir atendimentos",
# like ZPRO's), each with its whole history. A conversation is skipped when the destination is
# not of its number, or when the contact already has an unresolved conversation there, so the
# number never ends up with two open conversations for the same customer.
class Inboxes::ConversationMigrationService
  pattr_initialize [:conversations!, :target_inbox!, :user!]

  def perform
    result = { moved: 0, skipped: 0 }
    conversations.each do |conversation|
      result[migrate(conversation) ? :moved : :skipped] += 1
    end
    result
  end

  private

  def migrate(conversation)
    return false unless same_number?(conversation.inbox)
    return false if open_in_target?(conversation)

    ConversationTools::InboxTransferService.new(conversation: conversation, inbox: target_inbox, user: user).perform
    true
  rescue ConversationTools::Error
    false
  end

  def same_number?(inbox)
    @same_number ||= {}
    @same_number.fetch(inbox.id) do
      @same_number[inbox.id] = inbox.migration_targets.map(&:id).include?(target_inbox.id)
    end
  end

  def open_in_target?(conversation)
    target_inbox.conversations.where(contact_id: conversation.contact_id).where.not(status: :resolved).exists?
  end
end
