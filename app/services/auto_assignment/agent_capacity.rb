# Of the given agents, those still below their simultaneous limit. The count is each agent's
# open conversations in the whole account (every team together; conversations on hold don't
# count) and the limit is the smallest among the limits of the teams they belong to and their
# own limit in any of those teams. An agent with no limit anywhere has none.
class AutoAssignment::AgentCapacity
  pattr_initialize [:account!]

  def user_ids_below_limit(user_ids)
    limits = limits_for(user_ids)
    return user_ids if limits.empty?

    counts = account.conversations.open.not_on_hold.where(assignee_id: limits.keys).group(:assignee_id).count
    user_ids.reject { |user_id| limits.key?(user_id) && counts.fetch(user_id, 0) >= limits[user_id] }
  end

  private

  def limits_for(user_ids)
    memberships = TeamMember.joins(:team).where(user_id: user_ids, teams: { account_id: account.id }).includes(:team)
    memberships.each_with_object({}) do |member, limits|
      candidates = [member.assignment_limit, member.team.max_assignment_limit].compact
      next if candidates.empty?

      limits[member.user_id] = [limits[member.user_id], *candidates].compact.min
    end
  end
end
