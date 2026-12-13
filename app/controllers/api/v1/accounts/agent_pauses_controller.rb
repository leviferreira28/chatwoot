class Api::V1::Accounts::AgentPausesController < Api::V1::Accounts::BaseController
  OTHER_REASON_MAX_LENGTH = 60

  MAX_REPORT_RANGE = 92.days
  DEFAULT_REPORT_RANGE = 7.days
  MAX_REPORT_ROWS = 5000

  before_action :fetch_agent_pause, only: [:finish]
  before_action :check_authorization, except: [:finish]
  before_action :validate_report_range, only: [:index]

  def index
    @agent_pauses = agent_pauses_scope.where(started_at: report_since..report_until)
    @agent_pauses = @agent_pauses.where(user_id: params[:user_id]) if params[:user_id].present?
    @agent_pauses = @agent_pauses.where(pause_reason_id: params[:pause_reason_id]) if params[:pause_reason_id].present?
    @agent_pauses = @agent_pauses.includes(:user, :ended_by).order(started_at: :desc).limit(MAX_REPORT_ROWS)
  end

  def active
    @agent_pauses = agent_pauses_scope.open.includes(:user, :ended_by).order(:started_at)
    render :index
  end

  def current
    @agent_pause = agent_pauses_scope.open.find_by(user_id: Current.user.id)
    return head :no_content unless @agent_pause

    render :show
  end

  # pause_reason_id, or other_reason: the agent's own text for "Outro"
  def create
    return render_could_not_create_error(I18n.t('agent_pauses.errors.other_reason')) if other_reason_invalid?
    return render_could_not_create_error(I18n.t('agent_pauses.errors.invalid_teams')) unless valid_pause_teams?

    @agent_pause = AgentPauses::StartService.new(
      account_user: Current.account_user, pause_reason: chosen_pause_reason, other_reason: other_reason, team_ids: pause_team_ids
    ).perform
    render :show
  end

  def finish
    authorize(@agent_pause)
    @agent_pause = AgentPauses::FinishService.new(agent_pause: @agent_pause, ended_by: Current.user).perform
    render :show
  end

  private

  def other_reason
    @other_reason ||= params[:other_reason].to_s.strip.presence
  end

  def other_reason_invalid?
    params[:pause_reason_id].blank? && (other_reason.blank? || other_reason.length > OTHER_REASON_MAX_LENGTH)
  end

  def chosen_pause_reason
    return if params[:pause_reason_id].blank?

    PauseReason.active.where(account: Current.account).find(params[:pause_reason_id])
  end

  # None selected means a pause for every team
  def pause_team_ids
    @pause_team_ids ||= Array(params[:team_ids]).compact_blank.map(&:to_i).uniq
  end

  # An agent can only pause for teams they belong to
  def valid_pause_teams?
    own_team_ids = Current.account.teams.joins(:team_members).where(team_members: { user_id: Current.user.id }).ids
    (pause_team_ids - own_team_ids).empty?
  end

  def agent_pauses_scope
    AgentPause.where(account: Current.account)
  end

  def fetch_agent_pause
    @agent_pause = agent_pauses_scope.find(params[:id])
  end

  def report_since
    @report_since ||= params[:since].present? ? Time.zone.at(params[:since].to_i) : DEFAULT_REPORT_RANGE.ago
  end

  def report_until
    @report_until ||= params[:until].present? ? Time.zone.at(params[:until].to_i) : Time.current
  end

  def validate_report_range
    return if report_since <= report_until && report_until - report_since <= MAX_REPORT_RANGE

    render_could_not_create_error(I18n.t('agent_pauses.errors.invalid_range'))
  end
end
