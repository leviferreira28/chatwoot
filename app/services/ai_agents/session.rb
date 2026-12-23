# Where the AI stands in one conversation, kept with what its tools learned
# (AgentConversationState, key "ia"): whether it is answering, the agent with the
# conversation, the last customer message already answered, the handoff between agents and
# how many times the conversation came back to an agent.
class AiAgents::Session
  KEY = 'ia'.freeze
  MAX_RETURNS = 2

  pattr_initialize :conversation

  def state
    @state ||= AgentConversationState.for_conversation(conversation)
  end

  # nil: never touched, true: the AI answers, false: people took over
  def active
    data['ativa']
  end

  def fresh?
    active.nil?
  end

  def active?
    active == true
  end

  def agent
    agent_id = data['agente_id']
    agent_id && conversation.account.ai_agents.active.find_by(id: agent_id)
  end

  def last_answered_id
    data['ultima_id'].to_i
  end

  def handoff
    data['handoff'] || {}
  end

  def returns
    data['reentradas'].to_i
  end

  def start!(agent)
    save!('ativa' => true, 'agente_id' => agent.id)
  end

  # The handoff goes only to the first answer of the agent that received it, as in n8n:
  # on the next turns the agent doesn't take itself as just arrived (no new presentation)
  def answered!(message_id)
    save!('ultima_id' => message_id, 'handoff' => {})
  end

  # The conversation moves to another agent; coming back to one already visited counts as a return
  def transfer!(agent, handoff)
    visited = Array(data['visitados'])
    save!('agente_id' => agent.id, 'handoff' => handoff, 'visitados' => (visited | [agent.id]),
          'reentradas' => returns + (visited.include?(agent.id) ? 1 : 0))
  end

  def stop!
    save!('ativa' => false)
  end

  # "Retomar conversa parada": the step reached ('etapa' 1, 2 or 3 = closed) and when, for the
  # customer's last message ('cliente_id'); a newer customer message starts over at 0
  def followup_for(customer_message_id)
    current = data['retomada'] || {}
    current['cliente_id'] == customer_message_id ? current : {}
  end

  # Moves to the step, unless another run already did (true when this one moved it)
  def followup_step!(customer_message_id, step)
    moved = false
    state.with_lock do
      next if followup_for(customer_message_id)['etapa'].to_i >= step

      followup = { 'cliente_id' => customer_message_id, 'etapa' => step, 'em' => Time.current.iso8601 }
      state.update!(data: state.data.merge(KEY => data.merge('retomada' => followup)))
      moved = true
    end
    moved
  end

  # What another process saved meanwhile (a person took over, a tool stored the customer)
  def reload!
    state.reload
    self
  end

  # A new contact after the conversation was resolved starts over: the AI session and what
  # the tools learned (customer chosen, contract, invoices) are both forgotten
  def reset!
    state.reset!
  end

  private

  def data
    state.data[KEY] || {}
  end

  # The lock in store! reloads the record, so the merge starts from what is saved now
  def save!(changes)
    state.with_lock { state.update!(data: state.data.merge(KEY => data.merge(changes))) }
  end
end
