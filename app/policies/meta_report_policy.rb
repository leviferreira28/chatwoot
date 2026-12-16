class MetaReportPolicy < ApplicationPolicy
  # "Relatórios › Meta": administrators and permission groups that may see it
  def show?
    @account_user.kz_report_allowed?('meta')
  end
end
