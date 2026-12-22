# The priority a conversation reaches the team with when an AI agent hands it over: the
# service reason's, raised to urgent when the connection diagnosis of the selected contract was
# critical or that contract has an active HubSoft alert (maintenance or a failure on its
# network). Nil when there is none.
class AiAgents::EscalationPriority
  URGENT = 'urgent'.freeze
  CRITICAL = 'critica'.freeze

  pattr_initialize [:state!, :service_reason]

  def value
    return URGENT if critical_diagnosis? || active_alert?

    service_reason&.priority
  end

  private

  def critical_diagnosis?
    diagnosis = state.data['diagnostico'] || {}
    diagnosis['severity'] == CRITICAL && diagnosis['contrato_id'].to_s == state.data['contrato_selecionado'].to_s
  end

  def active_alert?
    state.selected_contract&.dig('alerta').present?
  end
end
