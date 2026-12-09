class AccountAppearancePolicy < ApplicationPolicy
  def update?
    @account_user.administrator?
  end
end
