# Tracks how many conversations in a row the inbox handed to the same agent, so that
# inbox.consecutive_assignment_limit can pass the next one to someone else.
class AutoAssignment::ConsecutiveAssignmentTracker
  STREAK_TTL = 1.day

  pattr_initialize [:inbox!]

  # Drops the agent on a streak once they reach the limit, unless nobody else is available
  def filter_agents(agents)
    limit = inbox.consecutive_assignment_limit
    return agents if limit.blank?

    streak_agent_id, streak_count = current_streak
    return agents if streak_agent_id.blank? || streak_count < limit

    other_agents = agents.reject { |agent_member| agent_member.user_id == streak_agent_id }
    other_agents.empty? ? agents : other_agents
  end

  def track(agent)
    streak_agent_id, streak_count = current_streak
    new_count = streak_agent_id == agent.id ? streak_count + 1 : 1
    ::Redis::Alfred.setex(streak_key, "#{agent.id}:#{new_count}", STREAK_TTL)
  end

  def current_streak
    value = ::Redis::Alfred.get(streak_key)
    return [nil, 0] if value.blank?

    value.split(':').map(&:to_i)
  end

  private

  def streak_key
    format(::Redis::Alfred::AUTO_ASSIGNMENT_STREAK_KEY, inbox_id: inbox.id)
  end
end
