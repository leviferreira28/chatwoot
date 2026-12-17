# Asks the engine how the session is and, while it waits for the phone, which QR code to
# show. The settings page polls this until the session is connected.
class WhatsappQr::ConnectionStateService
  pattr_initialize [:connection!]

  def connect
    connection.client.connect(webhook_url: connection.webhook_url)
    connection.update!(status: :connecting) unless connection.status == 'connected'
    perform
  end

  def logout
    connection.client.logout
    connection.manual_logout = true
    connection.update!(status: :disconnected, connected_at: nil, lost_at: nil)
    perform
  end

  def perform
    sync_status(connection.client.logged_in?)
    { status: connection.status, phone_number: connection.phone_number, qr_code: (connection.client.qr_code if connection.status == 'connecting') }
  end

  private

  def sync_status(logged_in)
    return if connection.status == 'paused' # the inbox is inactive; its session is off on purpose

    if logged_in
      connection.update!(status: :connected, connected_at: connection.connected_at || Time.current)
    elsif connection.status == 'connected'
      connection.update!(status: :disconnected, connected_at: nil)
    end
  end
end
