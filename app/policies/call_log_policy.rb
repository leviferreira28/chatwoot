class CallLogPolicy < ApplicationPolicy
  # The calls report: administrators and permission groups that may see it
  def index?
    @account_user.kz_report_allowed?('calls')
  end
end
