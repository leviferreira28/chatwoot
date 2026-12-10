# Opens (or reuses) the contact's conversation in an inbox for an agent: the open or
# pending conversation of that inbox, else a new one assigned to the agent
class ConversationTools::StartService
  pattr_initialize [:contact!, :inbox!, :user!]

  def perform
    ConversationTools::InboxAccess.new(user: user, inbox: inbox).ensure!
    contact_inbox = ConversationTools::ContactInboxFinder.new(contact: contact, inbox: inbox).perform

    contact_inbox.conversations.where(status: %i[open pending]).order(last_activity_at: :desc).first ||
      Conversation.create!(account_id: inbox.account_id, inbox: inbox, contact: contact, contact_inbox: contact_inbox,
                           assignee: user, status: :open)
  end
end
