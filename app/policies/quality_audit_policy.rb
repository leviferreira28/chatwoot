class QualityAuditPolicy < ApplicationPolicy
  # Relatórios › Auditoria: administrators and permission groups that may see it read the
  # results; only administrators change the settings and start a month
  def index?
    @account_user.kz_report_allowed?('audit')
  end

  def show?
    index?
  end

  def report?
    index?
  end

  def create?
    @account_user.administrator?
  end
end
