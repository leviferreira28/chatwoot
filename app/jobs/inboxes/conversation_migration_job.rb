# "Transferir atendimentos" of a whole channel: its open and pending conversations go to the
# other inbox of the same WhatsApp number, in batches
class Inboxes::ConversationMigrationJob < ApplicationJob
  queue_as :default

  def perform(source_inbox, target_inbox, user)
    conversations = source_inbox.conversations.where(status: %i[open pending]).find_each
    Inboxes::ConversationMigrationService.new(conversations: conversations, target_inbox: target_inbox, user: user).perform
  end
end
