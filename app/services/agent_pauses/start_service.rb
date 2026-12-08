# Starts a pause for the agent and marks them busy so auto assignment skips them.
class AgentPauses::StartService
  pattr_initialize [:account_user!, :pause_reason!]

  def perform
    AgentPause.transaction do
      # Serializes concurrent starts for the same agent so only one open pause can exist
      account_user.lock!
      pause = AgentPause.create!(
        account_id: account_user.account_id,
        user_id: account_user.user_id,
        pause_reason: pause_reason,
        reason_name: pause_reason.name,
        max_duration_minutes: pause_reason.max_duration_minutes,
        started_at: Time.current
      )
      account_user.update!(availability: :busy)
      pause
    end
  end
end
