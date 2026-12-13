# "Balanceado": picks the agent who received the fewest conversations from this inbox today,
# so everyone ends the day with about the same number. "Por peso" is the same with each
# agent's team weight: received / weight, so a weight of 2 gets twice as many.
# Ties go to the agent with the fewest open conversations now, then at random.
class AutoAssignment::BalancedSelector
  pattr_initialize [:inbox!, { weights: {} }]

  def select_agent(available_agents)
    return nil if available_agents.empty?

    user_ids = available_agents.map(&:user_id)
    received = AutoAssignment::DailyAssignmentCounter.new(inbox: inbox).counts(user_ids)
    open_counts = AutoAssignment::LeastBusySelector.new(inbox: inbox).open_counts_by_user_id(user_ids)

    selected_user_id = user_ids.shuffle.min_by do |user_id|
      [received.fetch(user_id, 0).fdiv(weight(user_id)), open_counts.fetch(user_id, 0)]
    end

    available_agents.find { |inbox_member| inbox_member.user_id == selected_user_id }.user
  end

  private

  def weight(user_id)
    [weights.fetch(user_id, 1).to_i, 1].max
  end
end
