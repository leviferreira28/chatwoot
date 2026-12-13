# "Auditoria" › Alterações (administrators), newest first, with filters; record_type and
# record_id give one record's history (the "Auditar" buttons)
class Api::V1::Accounts::AuditEntriesController < Api::V1::Accounts::BaseController
  include AuditReportParams

  def index
    entries = AuditEntry.where(account: Current.account, created_at: report_since..report_until)
    entries = entries.where(user_id: params[:user_id]) if params[:user_id].present?
    entries = entries.where(action: params[:audit_action]) if params[:audit_action].present?
    entries = entries.where(screen: params[:screen]) if params[:screen].present?
    entries = entries.where(remote_ip: params[:ip].strip) if params[:ip].present?
    entries = entries.where(record_type: params[:record_type], record_id: params[:record_id]) if params[:record_id].present?
    render_page(entries)
  end

  private

  def present(entry)
    entry.slice(:id, :user_id, :user_name, :remote_ip, :action, :screen, :record_type, :record_id, :record_label, :details)
         .merge(created_at: entry.created_at.to_i)
  end
end
