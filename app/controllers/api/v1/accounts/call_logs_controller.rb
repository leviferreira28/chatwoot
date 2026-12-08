class Api::V1::Accounts::CallLogsController < Api::V1::Accounts::BaseController
  before_action :validate_params

  def create
    message = CallLogs::CreateService.new(
      account: Current.account,
      user: Current.user,
      phone: params[:phone],
      direction: params[:direction],
      status: params[:status],
      duration_seconds: params[:duration_seconds].to_i
    ).perform

    render json: { logged: message.present?, conversation_id: message&.conversation&.display_id }
  end

  private

  def validate_params
    valid = params[:phone].present? &&
            CallLogs::CreateService::DIRECTIONS.include?(params[:direction]) &&
            CallLogs::CreateService::STATUSES.include?(params[:status]) &&
            params[:duration_seconds].to_s.match?(/\A\d+\z/)
    return if valid

    render json: { error: I18n.t('call_logs.errors.invalid') }, status: :unprocessable_entity
  end
end
