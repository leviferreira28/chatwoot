class Api::V1::Accounts::CallLogsController < Api::V1::Accounts::BaseController
  MAX_REPORT_RANGE = 92.days
  DEFAULT_REPORT_RANGE = 7.days
  MAX_REPORT_ROWS = 5000
  # The browser reports the call after it ends, so its start can't be in the future
  # or older than a long call
  MAX_CALL_AGE = 1.day
  RECENT_CALLS_LIMIT = 30

  before_action :check_authorization, only: [:index]
  before_action :validate_report_range, only: [:index]
  before_action :validate_create_params, only: [:create]

  def index
    @call_logs = call_logs_scope.where(started_at: report_since..report_until)
    @call_logs = @call_logs.where(user_id: params[:user_id]) if params[:user_id].present?
    @call_logs = @call_logs.where(direction: params[:direction]) if params[:direction].present?
    @call_logs = @call_logs.where(status: params[:status]) if params[:status].present?
    @call_logs = @call_logs.includes(:user, :contact, :conversation).order(started_at: :desc).limit(MAX_REPORT_ROWS)
  end

  # The agent's own latest calls, for the softphone history
  def recent
    @call_logs = call_logs_scope.where(user: Current.user).includes(:user, :contact, :conversation)
                                .order(started_at: :desc).limit(RECENT_CALLS_LIMIT)
    render :index
  end

  def create
    call_log = CallLogs::CreateService.new(account: Current.account, user: Current.user, **call_attributes).perform

    render json: { logged: call_log.conversation_id.present?, conversation_id: call_log.conversation&.display_id }
  end

  private

  def call_logs_scope
    CallLog.where(account: Current.account)
  end

  def report_since
    @report_since ||= params[:since].present? ? Time.zone.at(params[:since].to_i) : DEFAULT_REPORT_RANGE.ago
  end

  def report_until
    @report_until ||= params[:until].present? ? Time.zone.at(params[:until].to_i) : Time.current
  end

  def validate_report_range
    filters_valid = (params[:direction].blank? || CallLog.directions.key?(params[:direction])) &&
                    (params[:status].blank? || CallLog.statuses.key?(params[:status]))
    return if filters_valid && report_since <= report_until && report_until - report_since <= MAX_REPORT_RANGE

    render json: { error: I18n.t('call_logs.errors.invalid_report') }, status: :unprocessable_entity
  end

  def call_attributes
    {
      phone: params[:phone], direction: params[:direction], status: params[:status],
      duration_seconds: params[:duration_seconds].to_i, started_at: Time.zone.at(params[:started_at].to_i),
      conversation_display_id: params[:conversation_id].presence&.to_i
    }
  end

  def validate_create_params
    valid = params[:phone].present? &&
            CallLog.directions.key?(params[:direction]) &&
            CallLog.statuses.key?(params[:status]) &&
            params[:duration_seconds].to_s.match?(/\A\d+\z/) &&
            valid_conversation_id? &&
            valid_started_at?
    return if valid

    render json: { error: I18n.t('call_logs.errors.invalid') }, status: :unprocessable_entity
  end

  # The conversation the agent called from, when the call started in one
  def valid_conversation_id?
    params[:conversation_id].blank? || params[:conversation_id].to_s.match?(/\A\d+\z/)
  end

  def valid_started_at?
    return false unless params[:started_at].to_s.match?(/\A\d+\z/)

    Time.zone.at(params[:started_at].to_i).between?(MAX_CALL_AGE.ago, Time.current)
  end
end
