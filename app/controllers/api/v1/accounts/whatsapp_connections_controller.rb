# Status of every WhatsApp number of the account, for the indicator above the conversation
# list (like ZPRO's): official numbers count as connected unless Meta asks to reconnect;
# QR code numbers report their session.
class Api::V1::Accounts::WhatsappConnectionsController < Api::V1::Accounts::BaseController
  def index
    inboxes = Current.account.inboxes.where(channel_type: %w[Channel::Whatsapp Channel::Api]).includes(:channel, :whatsapp_qr_connection)
    render json: { payload: inboxes.filter_map { |inbox| present(inbox) } }
  end

  private

  def present(inbox)
    status = status_of(inbox)
    status && { inbox_id: inbox.id, name: inbox.name, status: status }
  end

  def status_of(inbox)
    return inbox.whatsapp_qr_connection&.status if inbox.channel_type == 'Channel::Api'

    inbox.channel.try(:reauthorization_required?) ? 'disconnected' : 'connected'
  end
end
