class AccountVoipSettingPolicy < ApplicationPolicy
  def show?
    @account_user.administrator?
  end

  def update?
    @account_user.administrator?
  end

  def regenerate_webhook_token?
    @account_user.administrator?
  end

  def destroy?
    @account_user.administrator?
  end
end
