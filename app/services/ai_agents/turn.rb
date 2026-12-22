# One turn of the AI in a conversation: the customer messages not answered yet go through the
# message filters and then to the agent with the conversation, which answers and acts. A
# transfer lets the new agent answer the same messages, up to MAX_HANDOFFS times per turn.
class AiAgents::Turn
  MAX_HANDOFFS = 2

  pattr_initialize [:conversation!]

  def perform
    return unless session.active?
    return session.stop! if conversation.assignee_id.present?

    agent = session.agent || entry_agent
    return session.stop! if agent.nil?

    input = input_for(agent)
    return if input.pending.empty?
    return if filtered?(agent, input)

    AiAgents::Typing.new(conversation: conversation).show
    answer(agent, input, 0)
    delivery.deliver!
  end

  def waiting_transcription?
    agent = session.agent || entry_agent
    agent.present? && input_for(agent).waiting_transcription?
  end

  private

  def session
    @session ||= AiAgents::Session.new(conversation)
  end

  # Everything the turn says to the customer, sent in order after the turn
  def delivery
    @delivery ||= AiAgents::Delivery.new(conversation)
  end

  def entry_agent
    conversation.inbox.ai_agent_inbox&.ai_agent&.then { |agent| agent.active? ? agent : nil }
  end

  def input_for(agent)
    AiAgents::TurnInput.new(conversation: conversation, session: session, agent: agent)
  end

  def answer(agent, input, handoffs)
    call = AiAgents::ModelCall.new(agent: agent, conversation: conversation, system: prompt_for(agent, input), messages: input.messages)
    decision = AiAgents::Decision.parse(call.perform)
    # The AI took a while: a person may have answered or taken the conversation meanwhile
    return unless still_with_ai?

    log_step(agent, decision, call)
    actions = AiAgents::Actions.new(conversation: conversation, session: session, agent: agent, decision: decision,
                                    delivery: delivery, summary: call.escalation_summary)
    next_agent = actions.perform
    return answer(next_agent, input_for(next_agent), handoffs + 1) if next_agent && handoffs < MAX_HANDOFFS

    session.answered!(input.pending.last.id)
  rescue AiAgents::ModelCall::AllFailed => e
    failed(agent, input, e)
  end

  def still_with_ai?
    session.reload!.active? && conversation.reload.assignee_id.nil?
  end

  def failed(agent, input, error)
    return unless still_with_ai?

    log(agent, 'error', I18n.t('ai_agents.engine.all_failed'), { 'erro' => error.message.truncate(300) })
    AiAgents::Actions.new(conversation: conversation, session: session, agent: agent, decision: AiAgents::Decision.parse(''),
                          delivery: delivery).hand_over(I18n.t('ai_agents.engine.all_failed'))
    session.answered!(input.pending.last.id)
  end

  def filtered?(agent, input)
    filter = AiAgents::MessageFilter.new(message: input.pending.last, first: session.last_answered_id.zero?).perform
    return false if filter.nil?

    AiAgents::FilterAction.new(conversation: conversation, session: session, agent: agent, filter: filter).perform
    # After a reset this keeps only the message answered: the next one starts over
    session.answered!(input.pending.last.id)
    true
  end

  def prompt_for(agent, input)
    AiAgents::PromptBuilder.new(agent: agent, context: context_values(input)).perform[:prompt]
  end

  def context_values(input)
    known = AiAgents::StateContext.new(session.state.reload)
    {
      'telefone' => conversation.contact&.phone_number.to_s, 'nome_whatsapp' => input.contact_name,
      'protocolo' => ConversationTools::Protocol.for(conversation), 'data_hora' => AiAgents::TurnInput.now_text,
      'cliente' => known.customer, 'contrato' => known.contract
    }
  end

  def log_step(agent, decision, call)
    log(agent, 'step', decision.action, { 'agente' => agent.name, 'motivo' => decision.reason,
                                          'motivo_atendimento' => decision.service_reason, 'modelo' => call.model_used,
                                          'ferramentas' => call.tools_called, 'resumo_escalacao' => call.escalation_summary,
                                          'falhas' => call.failures }.compact_blank)
  end

  def log(agent, kind, title, details)
    ConversationAiLog.create!(account: conversation.account, conversation: conversation, kind: kind, title: title.to_s.truncate(255),
                              details: details.merge('agente' => agent.name))
  end
end
