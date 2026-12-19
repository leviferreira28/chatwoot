# Sets which channels the AI agents answer: for each inbox given, an agent turns the channel
# on with that agent taking the first message, and no agent turns it off. Inboxes left out
# keep what they have. All or nothing.
class AiAgents::ChannelAssignment
  pattr_initialize [:account!, :assignments!]

  def perform
    AiAgentInbox.transaction do
      assignments.each { |assignment| apply(assignment[:inbox_id], assignment[:ai_agent_id]) }
    end
  end

  private

  def apply(inbox_id, agent_id)
    inbox = account.inboxes.find(inbox_id)
    return AiAgentInbox.where(inbox: inbox).destroy_all if agent_id.blank?

    link = AiAgentInbox.find_or_initialize_by(inbox: inbox)
    link.update!(account: account, ai_agent: account.ai_agents.find(agent_id))
  end
end
