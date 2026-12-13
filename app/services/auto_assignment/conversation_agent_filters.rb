# Which of the available agents may take a given conversation: their own or the inbox's
# simultaneous limit, the agent who let it time out (avoided while someone else is free), the
# agents who returned it (never the same day), and the customer's own agent (carteirização).
module AutoAssignment::ConversationAgentFilters
  private

  # An agent's own limit in the conversation's team replaces the inbox's limit for them
  def filter_agents_by_assignment_limit(agents, conversation)
    team = conversation&.team
    own_limits = team ? team.assignment_limits : {}
    at_own_limit = own_limits.empty? ? [] : team.agent_ids_at_own_limit
    at_inbox_limit = inbox.agent_ids_over_assignment_limit
    return agents if at_own_limit.empty? && at_inbox_limit.empty?

    agents.reject do |agent_member|
      own_limits.key?(agent_member.user_id) ? at_own_limit.include?(agent_member.user_id) : at_inbox_limit.include?(agent_member.user_id)
    end
  end

  # Prefer someone else after a response timeout, but fall back to the same agent when nobody else is free
  def skip_agent_who_timed_out(agents, conversation)
    return agents if conversation.nil?

    skipped_agent_id = AutoAssignment::ResponseTimeout.new(conversation: conversation).skipped_agent_id
    return agents if skipped_agent_id.blank?

    other_agents = agents.reject { |agent_member| agent_member.user_id == skipped_agent_id }
    other_agents.empty? ? agents : other_agents
  end

  # An agent who returned the conversation with a reason ("Devolver") never gets it back the
  # same day, even if it has to wait for someone else
  def skip_agents_who_returned_it(agents, conversation)
    return agents if conversation.nil?

    returned_by = ConversationReturn.returned_by_ids(conversation)
    return agents if returned_by.empty?

    agents.reject { |agent_member| returned_by.include?(agent_member.user_id) }
  end

  # Carteirização: a customer an agent kept for themselves goes straight to that agent while
  # it lasts, if they can take it now; otherwise the usual rule applies
  def loyal_agent(agents, conversation)
    agent_id = conversation&.contact&.loyal_agent_id
    return if agent_id.blank?

    agents.find { |agent_member| agent_member.user_id == agent_id }&.user
  end
end
