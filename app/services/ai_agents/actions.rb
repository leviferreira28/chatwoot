# Carries out the AI's decision in the conversation: the reply goes to the customer and the
# action moves the conversation. "transferir" changes agent (the new one answers the same
# message; after MAX_RETURNS returns it goes to people), "escalar" hands over to the team of
# the reason of service with a note for it, "encerrar" resolves the conversation.
class AiAgents::Actions
  pattr_initialize [:conversation!, :session!, :agent!, :decision!, { summary: nil }]

  # The agent that answers next in this turn, after a transfer; nil otherwise
  def perform
    case decision.action
    when 'transferir' then transfer
    when 'escalar' then escalate
    when 'encerrar' then close
    else outbox.reply(decision.reply) && nil
    end
  end

  # Every model failed, or the AI asked for something impossible: a person takes over
  def hand_over(note)
    outbox.reply(I18n.t('ai_agents.engine.hand_over_reply'))
    hand_to_team(nil, note)
  end

  private

  def transfer
    target = transfer_target
    return hand_to_team(reason, I18n.t('ai_agents.engine.no_target', role: decision.new_agent)) if target.nil?
    return escalate if too_many_returns?(target)

    outbox.reply(decision.reply) if decision.reply.present?
    record_transfer(target)
    target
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
    outbox.reply(decision.reply) if decision.reply.present?
    hand_to_team(reason, summary.presence || decision.reason)
    nil
  end

  def close
    outbox.reply(decision.reply) if decision.reply.present?
    conversation.resolved!
    nil
  end

  # Note for the team, the label and team of the reason, and the conversation back to people
  def hand_to_team(service_reason, details)
    outbox.note(I18n.t('ai_agents.engine.escalation_note', agent: agent.name, reason: service_reason&.name || '-',
                                                           details: details.presence || '-'))
    session.stop!
    conversation.add_labels([service_reason.label_title]) if service_reason&.label_title.present?
    conversation.update!(team: service_reason&.team || conversation.team, status: :open)
    # A closed team: the customer learns now when it opens (sent once, also on team change)
    Teams::OutOfOfficeMessageService.new(conversation: conversation).perform
    nil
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
