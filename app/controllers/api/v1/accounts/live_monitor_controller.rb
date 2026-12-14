# Live monitor ("Monitoramento"): administrators follow the whole account, team supervisors
# their teams. Besides the picture, the supervisor ends pauses, moves conversations to an
# agent, a team or back to the queue, distributes a queue now and reads a conversation.
class Api::V1::Accounts::LiveMonitorController < Api::V1::Accounts::BaseController
  MAX_CONVERSATIONS_PER_MOVE = 200
  MESSAGES_SHOWN = 60
  TRANSFER_TARGETS = %w[agent team queue].freeze

  before_action :check_monitor_access

  def show
    render json: LiveMonitor::Overview.new(scope: monitor_scope, day_start: day_start).perform
  end

  def messages
    conversation = monitor_scope.conversations.find_by!(display_id: params.require(:conversation_id))
    latest = conversation.messages.includes(:sender, :attachments).reorder(created_at: :desc).limit(MESSAGES_SHOWN).reverse
    render json: { payload: latest.map { |message| present_message(message) } }
  end

  def end_pause
    agent_pause = AgentPause.open.find_by!(account: Current.account, user_id: agent_in_scope_id)
    AgentPauses::FinishService.new(agent_pause: agent_pause, ended_by: Current.user).perform
    head :ok
  end

  def transfer
    return render_could_not_create_error(I18n.t('live_monitor.errors.invalid_transfer')) unless valid_transfer?

    LiveMonitor::TransferService.new(
      conversations: conversations_to_move, target: params[:target], agent: target_agent, team: target_team, moved_by: Current.user
    ).perform
    head :ok
  end

  # Hands out the queue's waiting conversations now; a closed queue keeps them waiting
  def distribute
    team = monitor_scope.teams.find(params.require(:team_id))
    inbox_ids = Current.account.conversations.open.unassigned.where(team: team).distinct.pluck(:inbox_id)
    inbox_ids.each { |inbox_id| AutoAssignment::AssignmentJob.enqueue_for_inbox(inbox_id) }
    render json: { inboxes: inbox_ids.size }
  end

  private

  def monitor_scope
    @monitor_scope ||= LiveMonitor::Scope.new(Current.account_user)
  end

  def check_monitor_access
    render json: { error: I18n.t('live_monitor.errors.forbidden') }, status: :forbidden unless monitor_scope.allowed?
  end

  # Start of today in the supervisor's time zone (sent by the browser)
  def day_start
    zone = ActiveSupport::TimeZone[params[:timezone].to_s] || Time.zone
    Time.current.in_time_zone(zone).beginning_of_day
  end

  def agent_in_scope_id
    user_id = params.require(:agent_id).to_i
    raise ActiveRecord::RecordNotFound unless monitor_scope.agent_ids.include?(user_id)

    user_id
  end

  def conversation_ids
    Array(params[:conversation_ids]).map(&:to_i).uniq
  end

  def conversations_to_move
    monitor_scope.conversations.where(display_id: conversation_ids)
  end

  def valid_transfer?
    return false unless TRANSFER_TARGETS.include?(params[:target])
    return false if conversation_ids.empty? || conversation_ids.size > MAX_CONVERSATIONS_PER_MOVE
    return target_agent.present? if params[:target] == 'agent'
    return target_team.present? if params[:target] == 'team'

    true
  end

  # Any agent or team of the account: a supervisor may move work out of their own teams
  def target_agent
    @target_agent ||= Current.account.users.find_by(id: params[:agent_id]) if params[:agent_id].present?
  end

  def target_team
    @target_team ||= Current.account.teams.find_by(id: params[:team_id]) if params[:team_id].present?
  end

  def present_message(message)
    {
      id: message.id, content: message.content, message_type: message.message_type_before_type_cast, private: message.private,
      created_at: message.created_at.to_i, sender_name: message.sender.try(:available_name) || message.sender.try(:name),
      attachments: message.attachments.map { |attachment| { id: attachment.id, file_type: attachment.file_type, data_url: attachment.file_url } }
    }
  end
end
