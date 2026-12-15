class AgentPausePolicy < ApplicationPolicy
  # The pauses report: administrators and permission groups that may see it
  def index?
    @account_user.kz_report_allowed?('pauses')
  end

  def active?
    @account_user.administrator?
  end

  def current?
    true
  end

  def create?
    true
  end

  def finish?
    @account_user.administrator? || record.user_id == @user.id
  end
end
