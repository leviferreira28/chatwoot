# "Auditoria" › Acessos (administrators): sign-in attempts of the account's users
class Api::V1::Accounts::AccessLogsController < Api::V1::Accounts::BaseController
  include AuditReportParams

  def index
    render_page(AccessLog.of_account(Current.account).where(created_at: report_since..report_until).matching(params))
  end

  private

  def present(log)
    log.slice(:id, :user_id, :email, :success, :login_method, :failure_reason, :remote_ip, :user_agent)
       .merge(user_name: log.user&.available_name, created_at: log.created_at.to_i)
  end
end
