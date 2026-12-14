# Tracks how many conversations in a row the same agent received, so that the
# consecutive_assignment_limit of the rules in use (the conversation's team, or the inbox for
# a conversation with no team) can pass the next one to someone else. Each team keeps its own
# streak, apart from the inbox's.
class AutoAssignment::ConsecutiveAssignmentTracker
  STREAK_TTL = 1.day

  pattr_initialize [:inbox!, { rules: nil }]

  # Drops the agent on a streak once they reach the limit, unless nobody else is available
  def filter_agents(agents)
    limit = (rules || inbox).consecutive_assignment_limit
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
    return format(::Redis::Alfred::AUTO_ASSIGNMENT_TEAM_STREAK_KEY, team_id: rules.id) if rules.is_a?(Team)

    format(::Redis::Alfred::AUTO_ASSIGNMENT_STREAK_KEY, inbox_id: inbox.id)
  end
end
