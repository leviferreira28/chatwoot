# Numbers for the dashboard ("Painel", in the style of ZPRO) over a period, compared with
# the period of the same length right before it. Administrators see the whole account;
# agents see the conversations assigned to them and their own times.
class Painel::MetricsBuilder
  RESOLVED_EVENT = 'conversation_resolved'.freeze
  FIRST_RESPONSE_EVENT = 'first_response'.freeze
  REPLY_TIME_EVENT = 'reply_time'.freeze

  pattr_initialize [:account!, :user!, :range!, :time_zone!]

  def perform
    {
      summary: summary(range),
      previous: summary(previous_range),
      by_team: by_team,
      by_status: conversations(range).group(:status).count,
      by_inbox: by_inbox,
      timeline: timeline,
      agents: administrator? ? agents : [],
      ai_human: administrator? ? Painel::AiHumanBuilder.new(conversations: conversations(range)).perform : nil
    }
  end

  private

  def administrator?
    @administrator ||= account.account_users.find_by!(user_id: user.id).administrator?
  end

  def previous_range
    length = range.end - range.begin
    (range.begin - length)...range.begin
  end

  def conversations(period)
    scope = account.conversations.where(created_at: period)
    administrator? ? scope : scope.where(assignee_id: user.id)
  end

  def events(name, period)
    scope = ReportingEvent.where(account_id: account.id, name: name, created_at: period)
    administrator? ? scope : scope.where(user_id: user.id)
  end

  def summary(period)
    period_conversations = conversations(period)
    total = period_conversations.count
    outbound = outbound_count(period_conversations)
    {
      total: total, outbound: outbound, inbound: total - outbound,
      new_contacts: account.contacts.where(created_at: period).count,
      resolved: events(RESOLVED_EVENT, period).count,
      resolution_seconds: events(RESOLVED_EVENT, period).average(:value)&.round,
      first_response_seconds: events(FIRST_RESPONSE_EVENT, period).average(:value)&.round,
      reply_seconds: events(REPLY_TIME_EVENT, period).average(:value)&.round,
      csat: csat_responses(period).average(:rating)&.to_f&.round(1)
    }
  end

  # Conversations opened by the company: the first public message is ours (agent or template).
  # Messages sort by default, which a grouped subquery can't carry.
  def outbound_count(period_conversations)
    first_message_ids = Message.where(conversation_id: period_conversations.select(:id), private: false,
                                      message_type: [:incoming, :outgoing, :template])
                               .unscope(:order)
                               .group(:conversation_id)
                               .select(Message.arel_table[:id].minimum)
    Message.where(id: first_message_ids, message_type: [:outgoing, :template]).count
  end

  def csat_responses(period)
    scope = CsatSurveyResponse.where(account_id: account.id, created_at: period)
    administrator? ? scope : scope.where(assigned_agent_id: user.id)
  end

  def by_team
    counts = conversations(range).group(:team_id).count
    names = account.teams.where(id: counts.keys.compact).pluck(:id, :name).to_h
    counts.map { |team_id, count| { id: team_id, name: names[team_id], count: count } }.sort_by { |row| -row[:count] }
  end

  def by_inbox
    counts = conversations(range).group(:inbox_id).count
    inboxes = account.inboxes.where(id: counts.keys).index_by(&:id)
    counts.map do |inbox_id, count|
      inbox = inboxes[inbox_id]
      { id: inbox_id, name: inbox&.name, channel_type: inbox&.channel_type, count: count }
    end.sort_by { |row| -row[:count] }
  end

  def timeline
    conversations(range).group_by_day(:created_at, range: range, time_zone: time_zone).count
                        .map { |day, count| { date: day.to_s, count: count } }
  end

  def agents
    users = account.users.order(:name).to_a
    stats = agent_stats
    users.map do |agent|
      { id: agent.id, name: agent.available_name, email: agent.email, thumbnail: agent.avatar_url,
        **stats.transform_values { |values| values[agent.id] } }
    end
  end

  def agent_stats
    {
      open_now: account.conversations.open.where.not(assignee_id: nil).group(:assignee_id).count,
      assigned: conversations(range).where.not(assignee_id: nil).group(:assignee_id).count,
      resolved: events(RESOLVED_EVENT, range).group(:user_id).count,
      first_response_seconds: rounded(events(FIRST_RESPONSE_EVENT, range).group(:user_id).average(:value)),
      resolution_seconds: rounded(events(RESOLVED_EVENT, range).group(:user_id).average(:value)),
      csat: csat_responses(range).group(:assigned_agent_id).average(:rating).transform_values { |value| value.to_f.round(1) }
    }
  end

  def rounded(averages)
    averages.transform_values { |value| value&.round }
  end
end
