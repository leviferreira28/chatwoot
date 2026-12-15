class ConversationReturnPolicy < ApplicationPolicy
  # The returns report: administrators and permission groups that may see it
  def index?
    @account_user.kz_report_allowed?('returns')
  end
end
