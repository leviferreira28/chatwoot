# Inactivates or reactivates an inbox (Settings › Inboxes, administrators). Inactive: nobody
# sends from it, not even bulk messages, and the history stays; a WhatsApp QR session is
# paused keeping its keys (WhatsappQr::Client#pause), so reactivating needs no QR code. Other
# channels keep receiving what their provider sends.
class Inboxes::ActivationService
  pattr_initialize [:inbox!, :active!]

  def perform
    active ? reactivate : inactivate
    inbox
  end

  private

  def connection
    @connection ||= inbox.whatsapp_qr_connection
  end

  def pausable?
    connection.present? && connection.client.can_pause?
  end

  def inactivate
    inbox.update!(inactive_at: inbox.inactive_at || Time.current)
    return unless pausable?

    connection.client.pause
    connection.update!(status: 'paused', connected_at: nil, lost_at: nil)
  end

  def reactivate
    inbox.update!(inactive_at: nil)
    return unless pausable? && connection.status == 'paused'

    connection.client.resume
    connection.update!(status: 'connecting')
  end
end
