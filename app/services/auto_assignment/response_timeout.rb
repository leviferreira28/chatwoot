# Returns an auto-assigned conversation to the queue when the agent does not reply
# within the inbox's response_timeout_minutes. The agent who missed it is skipped
# the next time the conversation is distributed, as long as another agent is available.
class AutoAssignment::ResponseTimeout
  SKIPPED_AGENT_TTL = 1.day

  pattr_initialize [:conversation!]

  def schedule(agent)
    timeout_minutes = conversation.inbox.response_timeout_minutes
    return if timeout_minutes.blank?

    AutoAssignment::ResponseTimeoutJob.set(wait: timeout_minutes.minutes).perform_later(
      conversation_id: conversation.id,
      agent_id: agent.id,
      assigned_at: Time.current
    )
  end

  def release_if_unanswered(agent_id:, assigned_at:)
    released = conversation.with_lock do
      next false unless conversation.open? && conversation.assignee_id == agent_id
      next false if conversation.on_hold?
      next false if agent_replied_since?(agent_id, assigned_at)

      unassign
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

  def agent_replied_since?(agent_id, assigned_at)
    conversation.messages
                .outgoing
                .where(sender_type: 'User', sender_id: agent_id, private: false, created_at: assigned_at..)
                .exists?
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
