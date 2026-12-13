# "Auditoria" › Alterações (administrators), newest first, with filters; record_type and
# record_id give one record's history (the "Auditar" buttons)
class Api::V1::Accounts::AuditEntriesController < Api::V1::Accounts::BaseController
  include AuditReportParams

  def index
    render_page(AuditEntry.where(account: Current.account, created_at: report_since..report_until).matching(params))
  end

  private

  def present(entry)
    entry.slice(:id, :user_id, :user_name, :remote_ip, :action, :screen, :record_type, :record_id, :record_label, :details)
         .merge(created_at: entry.created_at.to_i)
  end
end
