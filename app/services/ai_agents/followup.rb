# "Retomar conversa parada" in one conversation (AiAgent#followup_settings), as the n8n
# follow-up flow did. While the AI holds the conversation and its last message is waiting for
# the customer, the agent picks it up again (step 1, then step 2) with a short message of its
# own models (AiAgents::FollowupMessage) and, still without an answer, closes it (step 3) with
# the protocol. A new customer message starts over. The close registers in HubSoft only when
# there was a demand: a reason of service the AI already set or, with a contract chosen, the
# agent's default reason.
class AiAgents::Followup
  STEP_DELAYS = { 1 => 'primeira_min', 2 => 'segunda_min', 3 => 'encerrar_min' }.freeze
  CLOSE_STEP = 3
  # The official WhatsApp only lets the company write within 24 h of the customer's last message
  CUSTOMER_WINDOW = 23.hours
  REASON_LOOKBACK = 30

  pattr_initialize [:conversation!, :agent!]

  def perform
    step = due_step
    return if step.nil? || !session.followup_step!(customer_message.id, step)

    step == CLOSE_STEP ? close : pick_up(step)
  end

  # The step to take now, or nil
  def due_step
    return unless agent.followup_hours? && waiting_for_customer?

    step = progress['etapa'].to_i + 1
    step if step <= CLOSE_STEP && within_reach?(step) && waited_since(step) <= agent.followup_settings[STEP_DELAYS[step]].minutes.ago
  end

  private

  def session
    @session ||= AiAgents::Session.new(conversation)
  end

  def progress
    session.followup_for(customer_message.id)
  end

  # Step 1 counts from the AI's last message, the next ones from the step before
  def waited_since(step)
    step == 1 ? last_message.created_at : Time.zone.parse(progress['em'])
  end

  # A conversation stopped too long ago (more than a night) is not picked up any more
  def within_reach?(step)
    step > 1 || last_message.created_at >= AiAgentFollowup::MAX_SILENCE.ago
  end

  # The AI holds the conversation, the last message is the AI's and the customer can still be written to
  def waiting_for_customer?
    with_this_agent? && last_message&.content_attributes&.dig('ai_agent').present? &&
      customer_message.present? && customer_message.created_at > CUSTOMER_WINDOW.ago
  end

  def with_this_agent?
    (conversation.open? || conversation.pending?) && conversation.assignee_id.nil? && session.active? && session.agent&.id == agent.id
  end

  def last_message
    @last_message ||= public_messages.where(message_type: %i[incoming outgoing]).reorder(id: :desc).first
  end

  def customer_message
    @customer_message ||= public_messages.where(message_type: :incoming).reorder(id: :desc).first
  end

  def public_messages
    conversation.messages.where(private: false)
  end

  def pick_up(step)
    text = AiAgents::FollowupMessage.new(conversation: conversation, agent: agent, step: step).perform
    return log(step, I18n.t('ai_agents.followup.failed')) if text.blank?

    deliver(text)
    log(step, I18n.t("ai_agents.followup.step_#{step}"))
  end

  def close
    text = AiAgents::FollowupMessage.new(conversation: conversation, agent: agent, step: CLOSE_STEP).perform
    text = I18n.t('ai_agents.followup.closing_text') if text.blank?
    ticket = closing_ticket
    deliver("#{text}\n\n#{I18n.t('ai_agents.followup.closing_footer', protocol: ConversationTools::Protocol.for(conversation))}",
            { 'action' => 'resolve', 'agent_id' => agent.id, 'ticket' => ticket }.compact)
    log(CLOSE_STEP, I18n.t(ticket ? 'ai_agents.followup.closed_registered' : 'ai_agents.followup.closed'))
  end

  def deliver(text, after = nil)
    delivery = AiAgents::Delivery.new(conversation)
    delivery.add(agent, text)
    delivery.after_last(after) if after
    delivery.deliver!
  end

  def closing_ticket
    reason = demand_reason
    return if reason.nil?

    AiAgents::ClosingTicket.new(conversation: conversation, state: session.state, agent: agent, service_reason: reason,
                                summary: I18n.t('ai_agents.followup.ticket_summary')).payload
  end

  # The reason of service the AI set last in this conversation (transfer, escalation...) or, with
  # a contract already chosen, the agent's default one; none: there was no demand to register
  def demand_reason
    steps = conversation.ai_logs.where(kind: 'step').reorder(id: :desc).limit(REASON_LOOKBACK)
    name = steps.filter_map { |entry| entry.details['motivo_atendimento'].presence }.first
    reason = name && conversation.account.service_reasons.active.find_by(name: name)
    reason || (session.state.selected_contract.present? ? agent.default_reason : nil)
  end

  def log(step, title)
    ConversationAiLog.create!(account: conversation.account, conversation: conversation, kind: 'step', title: title,
                              details: { 'agente' => agent.name, 'retomada' => step })
  end
end
