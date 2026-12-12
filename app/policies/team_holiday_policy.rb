class TeamHolidayPolicy < ApplicationPolicy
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

  def national?
    @account_user.administrator?
  end

  def cities?
    @account_user.administrator?
  end
end
