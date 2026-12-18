class AgentToolSettingPolicy < ApplicationPolicy
  def index?
    @account_user.administrator?
  end

  def settings?
    @account_user.administrator?
  end

  def run?
    @account_user.administrator?
  end

  def runs?
    @account_user.administrator?
  end
end
