# The live monitor's picture for one supervisor: the agents they follow (presence, pause and
# today's numbers), the queues of their teams and the open conversations in their scope.
class LiveMonitor::Overview
  CONVERSATION_LIMIT = 500
  LAST_MESSAGE_LENGTH = 120
  RESOLVED_EVENT = 'conversation_resolved'.freeze
  FIRST_RESPONSE_EVENT = 'first_response'.freeze

  pattr_initialize [:scope!, :day_start!]

  def perform
    {
      agents: agents.map { |account_user| present_agent(account_user) },
      teams: scope.teams.order(:name).map { |team| present_team(team) },
      conversations: open_conversations.first(CONVERSATION_LIMIT).map { |conversation| present_conversation(conversation) },
      truncated: open_conversations.size > CONVERSATION_LIMIT,
      automation_count: automation_count
    }
  end

  private

  delegate :account, to: :scope

  def agents
    account.account_users.where(user_id: scope.agent_ids).includes(user: { avatar_attachment: :blob })
  end

  # The longest waits first; the limit keeps a very large backlog from slowing the page
  def open_conversations
    @open_conversations ||= scope.conversations.includes(contact: { avatar_attachment: :blob })
                                 .order(Conversation.arel_table[:waiting_since].asc.nulls_last)
                                 .limit(CONVERSATION_LIMIT + 1).to_a
  end

  # Conversations still with the bot ("Automação") in the supervised teams
  def automation_count
    pending = account.conversations.pending
    scope.administrator? ? pending.count : pending.where(team_id: scope.team_ids).count
  end

  def present_agent(account_user)
    user = account_user.user
    {
      id: user.id, name: user.available_name, thumbnail: user.avatar_url, availability: availability[user.id.to_s] || 'offline',
      team_ids: agent_team_ids[user.id] || [], pause: present_pause(open_pauses[user.id])
    }.merge(todays_numbers(user.id))
  end

  def todays_numbers(user_id)
    {
      resolved_today: resolved_today[user_id] || 0, avg_first_response_seconds: first_response_today[user_id]&.round,
      last_activity_at: last_activity[user_id]&.to_i
    }
  end

  def present_team(team)
    {
      id: team.id, name: team.name, waiting: waiting_by_team[team.id] || 0, oldest_waiting_since: oldest_wait_by_team[team.id]&.to_i,
      member_ids: members_by_team[team.id] || [], auto_assign: team.allow_auto_assign.present?,
      own_hours: team.business_hours_enabled?, open_now: team.open_at?
    }
  end

  def present_conversation(conversation)
    {
      id: conversation.display_id, inbox_id: conversation.inbox_id, team_id: conversation.team_id,
      assignee_id: conversation.assignee_id, contact_name: conversation.contact&.name,
      contact_thumbnail: conversation.contact&.avatar_url,
      waiting_since: conversation.waiting_since&.to_i, created_at: conversation.created_at.to_i,
      last_activity_at: conversation.last_activity_at&.to_i, last_message: last_messages[conversation.id]
    }
  end

  # The latest customer or agent message of each listed conversation, like the chat list
  # shows: one grouped query for the ids and one for the messages
  def last_messages
    @last_messages ||= begin
      conversation_ids = open_conversations.first(CONVERSATION_LIMIT).map(&:id)
      # Message orders by created_at by default, which Postgres refuses next to GROUP BY
      latest_ids = Message.unscope(:order).where(conversation_id: conversation_ids, message_type: %i[incoming outgoing], private: false)
                          .group(:conversation_id).maximum(:id).values
      Message.where(id: latest_ids).includes(:attachments).to_h do |message|
        [message.conversation_id, present_last_message(message)]
      end
    end
  end

  def present_last_message(message)
    {
      content: message.content.to_s.truncate(LAST_MESSAGE_LENGTH), incoming: message.incoming?,
      attachment_type: message.attachments.first&.file_type, created_at: message.created_at.to_i
    }
  end

  def present_pause(pause)
    return if pause.nil?

    { id: pause.id, reason_name: pause.reason_name, started_at: pause.started_at.to_i, max_duration_minutes: pause.max_duration_minutes }
  end

  def availability
    @availability ||= OnlineStatusTracker.get_available_users(account.id)
  end

  def team_members
    @team_members ||= TeamMember.where(team_id: scope.teams.select(:id)).pluck(:team_id, :user_id)
  end

  def members_by_team
    @members_by_team ||= team_members.group_by(&:first).transform_values { |pairs| pairs.map(&:last) }
  end

  def agent_team_ids
    @agent_team_ids ||= team_members.group_by(&:last).transform_values { |pairs| pairs.map(&:first) }
  end

  def waiting_in_queues
    account.conversations.open.unassigned.where(team_id: scope.teams.select(:id))
  end

  def waiting_by_team
    @waiting_by_team ||= waiting_in_queues.group(:team_id).count
  end

  # The customer waiting longest for a reply in each queue
  def oldest_wait_by_team
    @oldest_wait_by_team ||= waiting_in_queues.group(:team_id).minimum(:waiting_since)
  end

  def open_pauses
    @open_pauses ||= AgentPause.open.where(account: account, user_id: scope.agent_ids).index_by(&:user_id)
  end

  def todays_events(name)
    ReportingEvent.where(account_id: account.id, name: name, created_at: day_start.., user_id: scope.agent_ids)
  end

  def resolved_today
    @resolved_today ||= todays_events(RESOLVED_EVENT).group(:user_id).count
  end

  def first_response_today
    @first_response_today ||= todays_events(FIRST_RESPONSE_EVENT).group(:user_id).average(:value)
  end

  def last_activity
    @last_activity ||= UserSession.where(user_id: scope.agent_ids).group(:user_id).maximum(:last_activity_at)
  end
end
