# "Auditoria" › Acessos (administrators): sign-in attempts of the account's users
class Api::V1::Accounts::AccessLogsController < Api::V1::Accounts::BaseController
  include AuditReportParams

  def index
    logs = AccessLog.of_account(Current.account).where(created_at: report_since..report_until)
    logs = logs.where(user_id: params[:user_id]) if params[:user_id].present?
    logs = logs.where(success: params[:success] == 'true') if params[:success].present?
    logs = logs.where(login_method: params[:login_method]) if params[:login_method].present?
    logs = logs.where(remote_ip: params[:q].strip).or(logs.where(email: params[:q].strip.downcase)) if params[:q].present?
    render_page(logs)
  end

  private

  def present(log)
    log.slice(:id, :user_id, :email, :success, :login_method, :failure_reason, :remote_ip, :user_agent)
       .merge(user_name: log.user&.available_name, created_at: log.created_at.to_i)
  end
end
