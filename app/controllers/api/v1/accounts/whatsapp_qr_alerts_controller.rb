# WhatsApp QR sessions that dropped by themselves, for the red banner on top of the dashboard:
# administrators see all of them, agents those of the inboxes they work. Only administrators
# get the "Reconectar" button (can_reconnect).
class Api::V1::Accounts::WhatsappQrAlertsController < Api::V1::Accounts::BaseController
  def index
    connections = WhatsappQrConnection.where(account_id: Current.account.id).lost_for_good.includes(:inbox)
    connections = connections.where(inbox_id: Current.user.assigned_inboxes.select(:id)) unless administrator?
    render json: { payload: connections.map { |connection| present(connection) }, can_reconnect: administrator? }
  end

  private

  def administrator?
    Current.account_user&.administrator?
  end

  def present(connection)
    { inbox_id: connection.inbox_id, inbox_name: connection.inbox.name, phone_number: connection.phone_number,
      provider: connection.provider, lost_at: connection.lost_at.to_i }
  end
end
