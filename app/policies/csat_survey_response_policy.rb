class CsatSurveyResponsePolicy < ApplicationPolicy
  # Administrators, and permission groups that may see the CSAT report
  def index?
    @account_user.kz_report_allowed?('csat')
  end

  def metrics?
    @account_user.kz_report_allowed?('csat')
  end

  def download?
    @account_user.kz_report_allowed?('csat')
  end
end

CsatSurveyResponsePolicy.prepend_mod_with('CsatSurveyResponsePolicy')
