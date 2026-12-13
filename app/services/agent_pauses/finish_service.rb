# Ends an open pause, recording who ended it, and puts the agent back online.
class AgentPauses::FinishService
  pattr_initialize [:agent_pause!, :ended_by!]

  def perform
    finished = AgentPause.transaction do
      agent_pause.lock!
      next agent_pause if agent_pause.ended_at.present?

      agent_pause.update!(ended_at: Time.current, ended_by: ended_by)
      put_agent_back_online if agent_pause.all_teams?
      agent_pause
    end
    # A pause for some teams leaves the agent online, so nothing else tells the queue they're back
    AutoAssignment::AgentAvailableTrigger.new(account_id: agent_pause.account_id, user_id: agent_pause.user_id).perform
    finished
  end

  private

  def put_agent_back_online
    AccountUser.find_by(account_id: agent_pause.account_id, user_id: agent_pause.user_id)&.update!(availability: :online)
  end
end
