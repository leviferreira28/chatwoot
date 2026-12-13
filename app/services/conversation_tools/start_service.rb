# Opens (or reuses) the contact's conversation in an inbox for an agent: the open or
# pending conversation of that inbox, else a new one. A new one is either with the agent
# (open, assigned to them) or waiting in the queue (pending, unassigned), in the chosen team,
# marked as started by an agent so the bot (n8n) stays out of it.
class ConversationTools::StartService
  STATUSES = %w[open pending].freeze

  pattr_initialize [:contact!, :inbox!, :user!, { status: 'open', team: nil }]

  def perform
    ConversationTools::InboxAccess.new(user: user, inbox: inbox).ensure!
    contact_inbox = ConversationTools::ContactInboxFinder.new(contact: contact, inbox: inbox).perform

    contact_inbox.conversations.where(status: %i[open pending]).order(last_activity_at: :desc).first ||
      Conversation.create!(account_id: inbox.account_id, inbox: inbox, contact: contact, contact_inbox: contact_inbox,
                           assignee: status == 'pending' ? nil : user, team: team, status: status,
                           additional_attributes: { Conversation::STARTED_BY_AGENT_KEY => true })
  end
end
