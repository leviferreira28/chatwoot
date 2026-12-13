# Starts a pause for the agent. A pause for every team marks them busy so auto assignment
# skips them; a pause for some teams keeps them online and only those teams skip them.
# Without a registered pause reason, the agent's own text ("Outro") names the pause.
class AgentPauses::StartService
  pattr_initialize [:account_user!, { pause_reason: nil, other_reason: nil, team_ids: [] }]

  def perform
    AgentPause.transaction do
      # Serializes concurrent starts for the same agent so only one open pause can exist
      account_user.lock!
      pause = AgentPause.create!(
        account_id: account_user.account_id,
        user_id: account_user.user_id,
        pause_reason: pause_reason,
        reason_name: pause_reason&.name || other_reason,
        max_duration_minutes: pause_reason&.max_duration_minutes,
        started_at: Time.current,
        team_ids: team_ids
      )
      account_user.update!(availability: :busy) if pause.all_teams?
      pause
    end
  end
end
