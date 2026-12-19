class ServiceReasonPolicy < ApplicationPolicy
  def index?
    @account_user.administrator?
  end

  def create?
    @account_user.administrator?
  end

  def update?
    @account_user.administrator?
  end

  def destroy?
    @account_user.administrator?
  end

  def hubsoft_options?
    @account_user.administrator?
  end

  def import_template?
    @account_user.administrator?
  end
end
