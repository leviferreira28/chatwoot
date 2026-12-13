# "Menos ocupado": picks the agent with the fewest open conversations right now, in any
# inbox of the account. Conversations on hold don't count. Ties are broken at random.
class AutoAssignment::LeastBusySelector
  pattr_initialize [:inbox!]

  def select_agent(available_agents)
    return nil if available_agents.empty?

    open_counts = open_counts_by_user_id(available_agents.map(&:user_id))
    fewest = open_counts.values.min
    selected_user_id = open_counts.select { |_user_id, count| count == fewest }.keys.sample

    available_agents.find { |inbox_member| inbox_member.user_id == selected_user_id }.user
  end

  def open_counts_by_user_id(user_ids)
    counts = inbox.account.conversations.open.not_on_hold.where(assignee_id: user_ids).group(:assignee_id).count
    user_ids.index_with { |user_id| counts.fetch(user_id, 0) }
  end
end
