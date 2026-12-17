# "Sair do modo suporte": the Super Admin leaves the account before the hour ends. Only a
# support access can be ended here; regular members are untouched.
class Api::V1::Accounts::SupportAccessesController < Api::V1::Accounts::BaseController
  def destroy
    return head :not_found unless Current.account_user&.support?

    Current.account_user.destroy!
    Rails.logger.info("[SUPPORT_ACCESS] ended account_id=#{Current.account.id} super_admin_id=#{Current.user.id}")
    head :ok
  end
end
