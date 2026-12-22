# What an AI agent's "encerrar" registers in HubSoft: an atendimento already closed, on the
# selected contract, of the service reason's type: the opening and closing the agent wrote
# itself (registro_abertura / registro_fechamento), or the summary of the conversation, which
# the job splits with the Assistant's AI when it can.
# Without HubSoft nothing; without a contract or a type, the reason it can't be registered.
class AiAgents::ClosingTicket
  SUMMARY_PREFIX = /\A\s*encerramento\s*:?\s*/i

  pattr_initialize [:conversation!, :state!, :agent!, :service_reason, :summary, :opening, :closing]

  def payload
    return unless conversation.account.hubsoft_setting&.enabled?
    return { 'skip' => 'no_service' } if service_id.blank?
    return { 'skip' => 'no_type' } if service_reason&.hubsoft_ticket_type_id.blank?

    { 'service_id' => service_id.to_i, 'ticket_type_id' => service_reason.hubsoft_ticket_type_id, 'description' => description,
      'origin' => origin, 'opening' => opening.presence, 'closing' => closing.presence,
      'author' => I18n.t('ai_agents.ticket.author', agent: agent.name) }.compact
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
