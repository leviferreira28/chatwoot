class AutoAssignment::AssignmentService
  pattr_initialize [:inbox!]

  def perform_bulk_assignment(limit: 100)
    return 0 unless inbox.auto_assignment_v2_enabled?
    return 0 unless inbox.enable_auto_assignment?

    conversations = unassigned_conversations(limit).to_a
    return 0 if conversations.empty?
    return 0 if inbox.available_agents.empty?

    assigned_count = 0
    conversations.each do |conversation|
      assigned_count += 1 if perform_for_conversation(conversation)
    end
    assigned_count
  end

  private

  def perform_for_conversation(conversation)
    return false unless assignable?(conversation)

    agent = find_available_agent(conversation)
    return false unless agent

    assign_conversation(conversation, agent)
  end

  def assignable?(conversation)
    conversation.status == 'open' &&
      conversation.assignee_id.nil?
  end

  def unassigned_conversations(limit)
    scope = exclude_closed_teams(inbox.conversations.unassigned.open)

    # Skip stale backlog with no activity beyond the age threshold
    policy = inbox.assignment_policy
    scope = apply_age_exclusions(scope, age_exclusion_hours(policy))

    # Apply conversation priority using assignment policy if available
    scope = if policy&.longest_waiting?
              scope.reorder(last_activity_at: :asc, created_at: :asc)
            else
              scope.reorder(created_at: :asc)
            end

    scope.limit(limit)
  end

  # Keeps conversations of closed teams from filling the batch while they can't be assigned
  def exclude_closed_teams(scope)
    closed_team_ids = inbox.account.teams.where(business_hours_enabled: true).select(&:closed_at?).map(&:id)
    return scope if closed_team_ids.empty?

    team_id = Conversation.arel_table[:team_id]
    scope.where(team_id.eq(nil).or(team_id.not_in(closed_team_ids)))
  end

  def age_exclusion_hours(policy)
    return policy.exclude_older_than_hours if policy

    AssignmentPolicy::DEFAULT_EXCLUDE_OLDER_THAN_HOURS
  end

  def apply_age_exclusions(scope, hours_threshold)
    return scope if hours_threshold.blank?

    hours = hours_threshold.to_i
    return scope unless hours.positive?

    # Use last_activity_at so reopened/active conversations aren't excluded by their original created_at
    scope.where('conversations.last_activity_at >= ?', hours.hours.ago)
  end

  def find_available_agent(conversation = nil)
    agents = filter_agents_by_team(inbox.available_agents, conversation)
    return nil if agents.nil?

    agents = skip_agents_paused_for_team(agents, conversation)
    agents = filter_agents_by_rate_limit(agents)
    agents = filter_agents_by_assignment_limit(agents)
    agents = skip_agent_who_timed_out(agents, conversation)
    agents = skip_agents_who_returned_it(agents, conversation)
    agents = consecutive_assignment_tracker.filter_agents(agents)
    return nil if agents.empty?

    agent_selector(conversation).select_agent(agents)
  end

  def filter_agents_by_team(agents, conversation)
    return agents if conversation&.team_id.blank?

    team = conversation.team
    return nil unless team&.auto_assign_now?

    # Agents taken out of the team's distribution still get transfers, just not from here
    agents.where(user_id: team.auto_assignable_member_ids)
  end

  def skip_agents_paused_for_team(agents, conversation)
    return agents if conversation&.team_id.blank?

    paused_user_ids = AgentPause.paused_user_ids_for_team(inbox.account_id, conversation.team_id)
    return agents if paused_user_ids.empty?

    agents.where.not(user_id: paused_user_ids)
  end

  def filter_agents_by_rate_limit(agents)
    agents.select do |agent_member|
      rate_limiter = build_rate_limiter(agent_member.user)
      rate_limiter.within_limit?
    end
  end

  def filter_agents_by_assignment_limit(agents)
    agent_ids_at_limit = inbox.agent_ids_over_assignment_limit
    return agents if agent_ids_at_limit.empty?

    agents.reject { |agent_member| agent_ids_at_limit.include?(agent_member.user_id) }
  end

  # Prefer someone else after a response timeout, but fall back to the same agent when nobody else is free
  def skip_agent_who_timed_out(agents, conversation)
    return agents if conversation.nil?

    skipped_agent_id = AutoAssignment::ResponseTimeout.new(conversation: conversation).skipped_agent_id
    return agents if skipped_agent_id.blank?

    other_agents = agents.reject { |agent_member| agent_member.user_id == skipped_agent_id }
    other_agents.empty? ? agents : other_agents
  end

  # An agent who returned the conversation with a reason ("Devolver") never gets it back the
  # same day, even if it has to wait for someone else
  def skip_agents_who_returned_it(agents, conversation)
    return agents if conversation.nil?

    returned_by = ConversationReturn.returned_by_ids(conversation)
    return agents if returned_by.empty?

    agents.reject { |agent_member| returned_by.include?(agent_member.user_id) }
  end

  def assign_conversation(conversation, agent)
    return false unless claim_and_assign(conversation, agent)

    conversation.reload

    rate_limiter = build_rate_limiter(agent)
    rate_limiter.track_assignment(conversation)
    consecutive_assignment_tracker.track(agent)
    AutoAssignment::DailyAssignmentCounter.new(inbox: inbox).track(agent)

    dispatch_assignment_event(conversation, agent)
    true
  end

  # Atomically claim the row so two bulk runs that overlap (the in-flight gate
  # is best-effort and can lapse on TTL) can't both assign the same conversation.
  def claim_and_assign(conversation, agent)
    Current.executed_by = inbox.assignment_policy || inbox

    Conversation.transaction do
      locked = inbox.conversations
                    .where(id: conversation.id).unassigned
                    .lock('FOR UPDATE SKIP LOCKED')
                    .first
      next false unless locked

      locked.update!(assignee: agent)
      true
    end
  ensure
    Current.executed_by = nil
  end

  def dispatch_assignment_event(conversation, agent)
    Rails.configuration.dispatcher.dispatch(
      Events::Types::ASSIGNEE_CHANGED,
      Time.zone.now,
      conversation: conversation,
      user: agent
    )
  end

  def build_rate_limiter(agent)
    AutoAssignment::RateLimiter.new(inbox: inbox, agent: agent)
  end

  def consecutive_assignment_tracker
    @consecutive_assignment_tracker ||= AutoAssignment::ConsecutiveAssignmentTracker.new(inbox: inbox)
  end

  def agent_selector(conversation)
    case inbox.distribution_mode
    when 'score' then score_selector
    when 'least_busy' then AutoAssignment::LeastBusySelector.new(inbox: inbox)
    when 'balanced' then AutoAssignment::BalancedSelector.new(inbox: inbox)
    when 'weighted' then AutoAssignment::BalancedSelector.new(inbox: inbox, weights: team_weights(conversation))
    else round_robin_selector
    end
  end

  # Without a team every agent weighs the same
  def team_weights(conversation)
    team = conversation&.team
    team ? team.distribution_weights : {}
  end

  def score_selector
    @score_selector ||= AutoAssignment::ScoreSelector.new(inbox: inbox)
  end

  def round_robin_selector
    @round_robin_selector ||= AutoAssignment::RoundRobinSelector.new(inbox: inbox)
  end
end

AutoAssignment::AssignmentService.prepend_mod_with('AutoAssignment::AssignmentService')
