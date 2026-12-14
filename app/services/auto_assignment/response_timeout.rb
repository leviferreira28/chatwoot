# Returns a conversation to the queue when the agent it reached (by distribution or transfer)
# doesn't start it ("Iniciar atendimento") within the response_timeout_minutes of its team (or of the
# inbox, for a conversation with no team). The
# agent who missed it is skipped the next time the conversation is distributed, as long as
# another agent is available, and the return goes to the "Devoluções" report.
class AutoAssignment::ResponseTimeout
  SKIPPED_AGENT_TTL = 1.day

  pattr_initialize [:conversation!]

  def schedule(agent)
    timeout_minutes = (conversation.team || conversation.inbox).response_timeout_minutes
    return if timeout_minutes.blank?

    AutoAssignment::ResponseTimeoutJob.set(wait: timeout_minutes.minutes).perform_later(
      conversation_id: conversation.id,
      agent_id: agent.id,
      assigned_at: Time.current
    )
  end

  def release_if_not_started(agent_id:, assigned_at:)
    released = conversation.with_lock do
      next false unless still_waiting_for?(agent_id, assigned_at)

      unassign
      ConversationReturn.record!(conversation: conversation, user_id: agent_id, kind: 'timeout')
      true
    end
    return unless released

    remember_skipped_agent(agent_id)
    AutoAssignment::AssignmentJob.enqueue_for_inbox(conversation.inbox_id)
  end

  def skipped_agent_id
    ::Redis::Alfred.get(skipped_agent_key)&.to_i
  end

  private

  # Same agent, still not started, and not handed to them again after this timer started
  def still_waiting_for?(agent_id, assigned_at)
    conversation.open? &&
      conversation.assignee_id == agent_id &&
      !conversation.on_hold? &&
      conversation.awaiting_accept? &&
      conversation.awaiting_accept_since.to_i <= assigned_at.to_i
  end

  def unassign
    Current.executed_by = conversation.inbox
    conversation.update!(assignee: nil)
  ensure
    Current.executed_by = nil
  end

  def remember_skipped_agent(agent_id)
    ::Redis::Alfred.setex(skipped_agent_key, agent_id, SKIPPED_AGENT_TTL)
  end

  def skipped_agent_key
    format(::Redis::Alfred::AUTO_ASSIGNMENT_SKIPPED_AGENT_KEY, conversation_id: conversation.id)
  end
end
