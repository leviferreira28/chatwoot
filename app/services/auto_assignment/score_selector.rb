# Picks the agent with the lowest score for the day in this inbox.
# Each open conversation assigned to the agent is worth 1 point (conversations on hold don't
# count, as Opa! Suite's external pending) and each conversation the agent resolved today is
# worth 2 points. Ties are broken at random.
class AutoAssignment::ScoreSelector
  OPEN_CONVERSATION_POINTS = 1
  RESOLVED_TODAY_POINTS = 2

  pattr_initialize [:inbox!]

  def select_agent(available_agents)
    return nil if available_agents.empty?

    scores = scores_by_user_id(available_agents.map(&:user_id))
    lowest_score = scores.values.min
    selected_user_id = scores.select { |_user_id, score| score == lowest_score }.keys.sample

    available_agents.find { |inbox_member| inbox_member.user_id == selected_user_id }.user
  end

  def scores_by_user_id(user_ids)
    open_counts = inbox.conversations.open.not_on_hold.where(assignee_id: user_ids).group(:assignee_id).count
    resolved_counts = resolved_today(user_ids).group(:user_id).count

    user_ids.index_with do |user_id|
      (open_counts.fetch(user_id, 0) * OPEN_CONVERSATION_POINTS) + (resolved_counts.fetch(user_id, 0) * RESOLVED_TODAY_POINTS)
    end
  end

  private

  def resolved_today(user_ids)
    ReportingEvent.where(
      account_id: inbox.account_id,
      name: 'conversation_resolved',
      inbox_id: inbox.id,
      user_id: user_ids,
      created_at: start_of_day..
    )
  end

  def start_of_day
    Time.current.in_time_zone(inbox.timezone).beginning_of_day
  end
end
