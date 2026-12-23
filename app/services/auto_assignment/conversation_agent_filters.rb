# Which of the available agents may take a given conversation: the simultaneous limit, the
# agent who let it time out (avoided while someone else is free; left out after repeated
# timeouts), the agents who returned it
# (never the same day), and the customer's own agent (carteirização).
module AutoAssignment::ConversationAgentFilters
  private

  # A conversation of a team: the limit counted across every team (AgentCapacity); with no
  # team, the inbox's limit
  def filter_agents_by_assignment_limit(agents, conversation)
    if conversation&.team
      allowed = AutoAssignment::AgentCapacity.new(account: inbox.account).user_ids_below_limit(agents.map(&:user_id))
      return agents.select { |agent_member| allowed.include?(agent_member.user_id) }
    end

    at_inbox_limit = inbox.agent_ids_over_assignment_limit
    agents.reject { |agent_member| at_inbox_limit.include?(agent_member.user_id) }
  end

  # Prefer someone else after a response timeout, but fall back to the same agent when nobody
  # else is free; an agent who let it time out repeatedly today doesn't get it back at all, so
  # it can't bounce between the queue and the only agent online
  def skip_agent_who_timed_out(agents, conversation)
    return agents if conversation.nil?

    gave_up_on = ConversationReturn.timed_out_too_often_ids(conversation)
    agents = agents.reject { |agent_member| gave_up_on.include?(agent_member.user_id) }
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
