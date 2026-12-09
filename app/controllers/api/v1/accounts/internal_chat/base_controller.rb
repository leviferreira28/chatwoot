class Api::V1::Accounts::InternalChat::BaseController < Api::V1::Accounts::BaseController
  private

  def account_user_ids(ids)
    Current.account.account_users.where(user_id: Array(ids)).pluck(:user_id)
  end

  def fetch_room
    @room = InternalChat::Room.where(account: Current.account).visible_to(Current.user).find(params[:room_id] || params[:id])
  end
end
