# What needs the user's attention now, for the home page: their conversations, the queue
# and the bot in their inboxes, what they resolved today and, for administrators, the team.
class Painel::HomeBuilder
  RESOLVED_EVENT = 'conversation_resolved'.freeze

  pattr_initialize [:account!, :user!, :time_zone!]

  def perform
    payload = {
      my_open: my_open.count,
      my_on_hold: my_open.count - my_open.not_on_hold.count,
      waiting: inbox_conversations.open.where(assignee_id: nil).count,
      automation: inbox_conversations.pending.count,
      resolved_today: resolved_today
    }
    administrator? ? payload.merge(team_overview) : payload
  end

  private

  def account_user
    @account_user ||= account.account_users.find_by!(user_id: user.id)
  end

  def administrator?
    account_user.administrator?
  end

  def my_open
    account.conversations.open.where(assignee_id: user.id)
  end

  def inbox_conversations
    scope = account.conversations
    return scope if administrator?

    scope.where(inbox_id: user.inboxes.where(account_id: account.id).select(:id))
  end

  def resolved_today
    day_start = Time.current.in_time_zone(time_zone).beginning_of_day
    ReportingEvent.where(account_id: account.id, name: RESOLVED_EVENT, user_id: user.id, created_at: day_start..).count
  end

  def team_overview
    presence = OnlineStatusTracker.get_available_users(account.id) || {}
    {
      online_agents: presence.values.count('online'),
      paused_agents: AgentPause.open.where(account_id: account.id).count,
      open_total: account.conversations.open.count
    }
  end
end
