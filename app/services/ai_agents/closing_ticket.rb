# What an AI agent's "encerrar" registers in HubSoft: an atendimento already closed, on the
# selected contract, of the service reason's type, with the summary of the conversation (the
# job splits it into opening and closing when the Assistant's AI can write them).
# Without HubSoft nothing; without a contract or a type, the reason it can't be registered.
class AiAgents::ClosingTicket
  SUMMARY_PREFIX = /\A\s*encerramento\s*:?\s*/i

  pattr_initialize [:conversation!, :state!, :agent!, :service_reason, :summary]

  def payload
    return unless conversation.account.hubsoft_setting&.enabled?
    return { 'skip' => 'no_service' } if service_id.blank?
    return { 'skip' => 'no_type' } if service_reason&.hubsoft_ticket_type_id.blank?

    { 'service_id' => service_id.to_i, 'ticket_type_id' => service_reason.hubsoft_ticket_type_id, 'description' => description,
      'origin' => origin, 'author' => I18n.t('ai_agents.ticket.author', agent: agent.name) }
  end

  private

  def service_id
    state.selected_contract&.dig('contrato_id').presence ||
      conversation.custom_attributes&.dig(Hubsoft::CustomerLookupService::SELECTED_SERVICE_ATTRIBUTE)
  end

  # The line on top of the opening when the record is split (AiAgents::ClosingTicketJob)
  def origin
    I18n.t('ai_agents.ticket.origin', agent: agent.name, conversation: conversation.display_id, reason: service_reason.name)
  end

  def description
    I18n.t('ai_agents.ticket.description', agent: agent.name, conversation: conversation.display_id, reason: service_reason.name,
                                           summary: summary.to_s.sub(SUMMARY_PREFIX, '').presence || '-')
  end
end
