# Registers in HubSoft, already closed, the conversation an AI agent closed
# (AiAgents::ClosingTicket). A pending atendimento of the same type is kept instead of a new
# one; whatever stops the registration shows as a note in the conversation.
class AiAgents::ClosingTicketJob < ApplicationJob
  queue_as :default

  def perform(conversation_id, ticket)
    conversation = Conversation.find_by(id: conversation_id)
    return if conversation.nil?
    return note(conversation, I18n.t("ai_agents.ticket.skipped.#{ticket['skip']}")) if ticket['skip']

    register(conversation, ticket)
  rescue Hubsoft::Client::Error => e
    note(conversation, I18n.t('ai_agents.ticket.failed', error: e.message.truncate(200)))
  end

  private

  def register(conversation, ticket)
    Hubsoft::OpenTicketService.new(
      client: Hubsoft::Client.new(conversation.account.hubsoft_setting), conversation: conversation,
      service_id: ticket['service_id'], ticket_type_id: ticket['ticket_type_id'], description: ticket['description'],
      author_name: ticket['author'], closed: true, skip_pending: true
    ).perform
  end

  def note(conversation, content)
    conversation.messages.create!(account: conversation.account, inbox: conversation.inbox, message_type: :activity, content: content)
  end
end
