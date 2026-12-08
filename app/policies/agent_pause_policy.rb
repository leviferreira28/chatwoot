class AgentPausePolicy < ApplicationPolicy
  def index?
    @account_user.administrator?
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
