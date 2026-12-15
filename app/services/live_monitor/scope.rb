# What a supervisor follows on the live monitor. Administrators see the whole account; an
# agent whose permission group has "Monitorar setor" sees the queues of their own teams,
# their members and the open conversations of those teams or held by those members.
class LiveMonitor::Scope
  attr_reader :account

  def initialize(account_user)
    @account_user = account_user
    @account = account_user.account
  end

  def allowed?
    administrator? || team_ids.any?
  end

  def administrator?
    @account_user.administrator?
  end

  def teams
    administrator? ? account.teams : account.teams.where(id: team_ids)
  end

  # The teams of an agent whose permission group may follow them ("Monitorar setor")
  def team_ids
    @team_ids ||= if @account_user.kz_allowed?('monitor_team')
                    TeamMember.joins(:team).where(user_id: @account_user.user_id, teams: { account_id: account.id }).pluck(:team_id)
                  else
                    []
                  end
  end

  def agent_ids
    @agent_ids ||= if administrator?
                     account.account_users.pluck(:user_id)
                   else
                     TeamMember.where(team_id: team_ids).distinct.pluck(:user_id)
                   end
  end

  def conversations
    open = account.conversations.open
    return open if administrator?

    open.where(team_id: team_ids).or(open.where(assignee_id: agent_ids))
  end
end
