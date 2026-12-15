class ReportPolicy < ApplicationPolicy
  # Administrators, and agents whose permission group may see reports ("Ver relatórios")
  def view?
    @account_user.administrator? || @account_user.kz_allowed?('view_reports')
  end
end

ReportPolicy.prepend_mod_with('ReportPolicy')
