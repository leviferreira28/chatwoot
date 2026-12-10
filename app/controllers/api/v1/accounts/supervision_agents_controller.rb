# Today's picture of every agent for the live supervision page: open pause, last activity
# and the day's resolved conversations and average first response. Presence (online, busy,
# offline) and the open conversations come from what the dashboard already has live.
class Api::V1::Accounts::SupervisionAgentsController < Api::V1::Accounts::BaseController
  RESOLVED_EVENT = 'conversation_resolved'.freeze
  FIRST_RESPONSE_EVENT = 'first_response'.freeze

  before_action :check_admin_authorization?

  def index
    render json: { payload: agent_ids.map { |user_id| present(user_id) } }
  end

  private

  def agent_ids
    @agent_ids ||= Current.account.account_users.pluck(:user_id)
  end

  # Start of today in the supervisor's time zone (sent by the browser)
  def day_start
    zone = ActiveSupport::TimeZone[params[:timezone].to_s] || Time.zone
    Time.current.in_time_zone(zone).beginning_of_day
  end

  def todays_events(name)
    ReportingEvent.where(account_id: Current.account.id, name: name, created_at: day_start.., user_id: agent_ids)
  end

  def resolved_today
    @resolved_today ||= todays_events(RESOLVED_EVENT).group(:user_id).count
  end

  def first_response_today
    @first_response_today ||= todays_events(FIRST_RESPONSE_EVENT).group(:user_id).average(:value)
  end

  def last_activity
    @last_activity ||= UserSession.where(user_id: agent_ids).group(:user_id).maximum(:last_activity_at)
  end

  def open_pauses
    @open_pauses ||= AgentPause.open.where(account: Current.account).index_by(&:user_id)
  end

  def present(user_id)
    {
      id: user_id, resolved_today: resolved_today[user_id] || 0, last_activity_at: last_activity[user_id]&.to_i,
      avg_first_response_seconds: first_response_today[user_id]&.round, pause: present_pause(open_pauses[user_id])
    }
  end

  def present_pause(pause)
    return if pause.nil?

    { id: pause.id, reason_name: pause.reason_name, started_at: pause.started_at.to_i, max_duration_minutes: pause.max_duration_minutes }
  end
end
