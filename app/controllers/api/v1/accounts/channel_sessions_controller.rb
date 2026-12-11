# Connection status of every channel of the account, for the "Canais / Sessões" page (like
# ZPRO's): QR code sessions report their engine session, channels Meta or the e-mail provider
# can revoke report whether they need reconnecting, the rest are always connected. Hybrid
# mode shows which unofficial session carries which official number.
class Api::V1::Accounts::ChannelSessionsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  def index
    inboxes = Current.account.inboxes.includes(:channel, :whatsapp_qr_connection)
    transports = hybrid_transports(inboxes)
    render json: { payload: inboxes.map { |inbox| present(inbox, transports) } }
  end

  private

  # QR inbox id -> name of the official inbox it carries
  def hybrid_transports(inboxes)
    inboxes.select { |inbox| inbox.channel_type == 'Channel::Whatsapp' && inbox.channel.hybrid? }
           .to_h { |inbox| [inbox.channel.hybrid_transport_inbox_id, inbox.name] }
  end

  def present(inbox, transports)
    connection = inbox.whatsapp_qr_connection
    {
      inbox_id: inbox.id, status: status_of(inbox, connection),
      phone_number: connection&.phone_number, provider: connection&.provider,
      changed_at: (connection || inbox.channel).updated_at.to_i,
      transport_for: transports[inbox.id]
    }
  end

  def status_of(inbox, connection)
    return connection.status if connection

    inbox.channel.try(:reauthorization_required?) ? 'disconnected' : 'connected'
  end
end
