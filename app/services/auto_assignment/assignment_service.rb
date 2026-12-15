class AutoAssignment::AssignmentService
  include AutoAssignment::ConversationAgentFilters

  DEFAULT_TEAM_GRACE = 15.seconds

  pattr_initialize [:inbox!]

  def perform_bulk_assignment(limit: 100)
    return 0 unless inbox.auto_assignment_v2_enabled?

    conversations = unassigned_conversations(limit).to_a
    return 0 if conversations.empty?
    return 0 if inbox.available_agents.empty?

    assigned_count = 0
    conversations.each do |conversation|
      assigned_count += 1 if perform_for_conversation(conversation)
    end
    retry_after_default_team_grace if @waiting_for_team
    assigned_count
  end

  private

  def perform_for_conversation(conversation)
    return false unless assignable?(conversation)

    return false unless adopt_default_team(conversation)
    return false unless distributes?(conversation)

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

  # Keeps conversations of closed queues from filling the batch while they can't be assigned:
  # teams with their own hours, and the rest by the inbox's working hours
  def exclude_closed_teams(scope)
    teams_with_hours = inbox.account.teams.where(business_hours_enabled: true).to_a
    closed_team_ids = teams_with_hours.select(&:closed_at?).map(&:id)
    team_id = Conversation.arel_table[:team_id]
    return scope.where(team_id.in(teams_with_hours.map(&:id) - closed_team_ids)) if inbox.out_of_office?
    return scope if closed_team_ids.empty?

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
    agents = filter_agents_by_assignment_limit(agents, conversation)
    agents = skip_agent_who_timed_out(agents, conversation)
    agents = skip_agents_who_returned_it(agents, conversation)
    return nil if agents.empty?

    loyal_agent(agents, conversation) || select_by_mode(agents, conversation)
  end

  def select_by_mode(agents, conversation)
    agents = consecutive_assignment_tracker(conversation).filter_agents(agents)
    agent_selector(conversation).select_agent(agents)
  end

  # A conversation that arrives with no team goes to the inbox's default team, whose rules
  # then distribute it. The team is saved together with the agent (claim_and_assign), so the
  # team change doesn't pick an agent of its own first; while nobody can take it, it waits in
  # the inbox queue and gets the team on the next run.
  def adopt_default_team(conversation)
    return true if conversation.team_id.present? || default_team.nil?

    # A bot handing over (n8n) may open the conversation and set its team in two calls: a
    # conversation that just changed waits a moment for its team before taking the default
    if conversation.updated_at > DEFAULT_TEAM_GRACE.ago
      @waiting_for_team = true
      return false
    end

    conversation.team = default_team
    true
  end

  def retry_after_default_team_grace
    AutoAssignment::AssignmentJob.set(wait: DEFAULT_TEAM_GRACE + 5.seconds).perform_later(inbox_id: inbox.id)
  end

  def default_team
    return @default_team if defined?(@default_team)

    @default_team = inbox.default_team
  end

  # As in Opa! Suite, each team turns its own distribution on or off; the inbox's switch
  # only covers conversations with no team (its general queue)
  def distributes?(conversation)
    conversation.team ? conversation.team.allow_auto_assign.present? : inbox.enable_auto_assignment?
  end

  # The rules of the conversation's team, or the inbox's for a conversation with no team
  def rules_for(conversation)
    conversation&.team || inbox
  end

  # Outside the queue's hours nobody gets the conversation automatically
  def filter_agents_by_team(agents, conversation)
    return (inbox.out_of_office? ? nil : agents) if conversation&.team_id.blank?

    team = conversation.team
    return nil unless team&.auto_assign_now?(inbox)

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

  def assign_conversation(conversation, agent)
    return false unless claim_and_assign(conversation, agent)

    conversation.reload

    rate_limiter = build_rate_limiter(agent)
    rate_limiter.track_assignment(conversation)
    consecutive_assignment_tracker(conversation).track(agent)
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

      locked.update!(assignee: agent, team_id: conversation.team_id)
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

  def consecutive_assignment_tracker(conversation)
    rules = rules_for(conversation)
    @consecutive_assignment_trackers ||= {}
    @consecutive_assignment_trackers[rules] ||= AutoAssignment::ConsecutiveAssignmentTracker.new(inbox: inbox, rules: rules)
  end

  def agent_selector(conversation)
    case rules_for(conversation).distribution_mode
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
