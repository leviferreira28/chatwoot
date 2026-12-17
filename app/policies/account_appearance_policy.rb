# Aparência (logos, colors, mascot, home page) is set by KzNet support: a Super Admin who
# entered the account, never the account's own administrators
class AccountAppearancePolicy < ApplicationPolicy
  def update?
    @account_user.administrator? && @user.is_a?(SuperAdmin)
  end
end
