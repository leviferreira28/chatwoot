# Carries out the AI's decision in the conversation: the reply goes into the turn's delivery
# (balloons sent in order) and the action moves the conversation. "transferir" changes agent
# (the new one answers the same message; after MAX_RETURNS returns it goes to people; an
# unknown or same agent keeps the conversation, as in n8n), "escalar" hands over to the team
# of the reason of service with a note for it, "encerrar" resolves the conversation. Moving
# the conversation to the team or resolving it waits for the last balloon; a resolved one is
# registered in HubSoft already closed, a handed over one only gets the note for the team. Calling the
# escalar() tool is the escalation, as in n8n (where the tool itself moved the ticket): the
# conversation goes to the team even when the reply came with another action.
class AiAgents::Actions
  pattr_initialize [:conversation!, :session!, :agent!, :decision!, :delivery!, { summary: nil }]

  # The agent that answers next in this turn, after a transfer; nil otherwise
  def perform
    return unstable(I18n.t('ai_agents.engine.anomalous_reply', size: decision.reply.length)) if decision.anomalous?

    return escalate unless summary.nil?

    case decision.action
    when 'transferir' then transfer
    when 'escalar' then escalate
    when 'encerrar' then close
    else say(decision.reply) && nil
    end
  end

  # Every model failed: a person takes over
  def hand_over(note)
    say(I18n.t('ai_agents.engine.hand_over_reply'))
    hand_to_team(nil, note)
  end

  private

  # The reply in balloons; too many balloons is an anomalous answer and a person takes over
  def say(text)
    return true if text.blank? || delivery.add(agent, text)

    unstable(I18n.t('ai_agents.engine.too_many_balloons'))
    false
  end

  def unstable(note)
    delivery.add_instability(agent)
    hand_to_team(nil, note)
  end

  def transfer
    target = transfer_target
    return keep_conversation if target.nil?
    return escalate if too_many_returns?(target)

    return nil unless say(decision.reply)

    record_transfer(target)
    target
  end

  # Transfer to an agent that doesn't exist or is this one: answers as a normal reply
  def keep_conversation
    log_activity(I18n.t('ai_agents.engine.no_target', role: decision.new_agent.presence || '-'))
    say(decision.reply.presence || AiAgents::Decision::DEFAULT_REPLY)
    nil
  end

  def transfer_target
    conversation.account.ai_agents.active.where.not(id: agent.id).find_by(role: decision.new_agent)
  end

  def too_many_returns?(target)
    session.returns >= AiAgents::Session::MAX_RETURNS && session.handoff['origem'] == target.role
  end

  def record_transfer(target)
    handoff = { 'origem' => agent.role, 'destino' => target.role, 'motivo' => decision.service_reason, 'resumo' => decision.reason }
    session.transfer!(target, handoff)
    log_activity(I18n.t('ai_agents.engine.transferred', from: agent.name, to: target.name, reason: decision.reason))
  end

  def escalate
    hand_to_team(reason, summary.presence || decision.reason) if say(decision.reply)
    nil
  end

  # Closed after the last balloon, and registered in HubSoft already closed (AiAgents::ClosingTicketJob)
  def close
    return nil unless say(decision.reply)

    ticket = AiAgents::ClosingTicket.new(conversation: conversation, state: session.state, agent: agent, service_reason: reason,
                                         summary: decision.reason, opening: decision.record_opening,
                                         closing: decision.record_closing).payload
    delivery.after_last({ 'action' => 'resolve', 'agent_id' => agent.id, 'ticket' => ticket }.compact)
    nil
  end

  # The note for the team now and the AI stops; the label, the team and the conversation back
  # to people after the last balloon
  def hand_to_team(service_reason, details)
    outbox.note(I18n.t('ai_agents.engine.escalation_note', agent: agent.name, reason: service_reason&.name || '-',
                                                           details: details.presence || '-') + contract_line)
    session.stop!
    priority = AiAgents::EscalationPriority.new(state: session.state, service_reason: service_reason).value
    delivery.after_last('action' => 'hand_to_team', 'team_id' => service_reason&.team_id, 'label' => service_reason&.label_title,
                        'priority' => priority, 'handoff' => { 'ticket_type_id' => service_reason&.hubsoft_ticket_type_id,
                                                               'summary' => details.presence }.compact)
    nil
  end

  # The contract the conversation is about, for the team (plan, address, speeds)
  def contract_line
    return '' if session.state.selected_contract.nil?

    "\n#{I18n.t('ai_agents.engine.escalation_contract', contract: AiAgents::StateContext.new(session.state).contract)}"
  end

  def reason
    @reason ||= conversation.account.service_reasons.active.find_by(name: decision.service_reason) || agent.default_reason
  end

  def outbox
    @outbox ||= AiAgents::Outbox.new(conversation: conversation, agent: agent)
  end

  def log_activity(content)
    conversation.messages.create!(account: conversation.account, inbox: conversation.inbox, message_type: :activity, content: content)
  end
end
