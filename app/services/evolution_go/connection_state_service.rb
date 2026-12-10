# Asks Evolution Go how the session is and, while it waits for the phone, which QR code to
# show. The settings page polls this until the session is connected.
class EvolutionGo::ConnectionStateService
  pattr_initialize [:connection!]

  def connect
    connection.client.connect(webhook_url: connection.webhook_url, events: EvolutionGoConnection::WEBHOOK_EVENTS)
    connection.update!(status: :connecting) unless connection.status == 'connected'
    perform
  end

  def logout
    connection.client.logout
    connection.update!(status: :disconnected, connected_at: nil)
    perform
  end

  def perform
    logged_in = connection.client.status.dig('data', 'LoggedIn') == true
    sync_status(logged_in)
    { status: connection.status, phone_number: connection.phone_number, qr_code: (qr_code if connection.status == 'connecting') }
  end

  private

  def sync_status(logged_in)
    if logged_in
      connection.update!(status: :connected, connected_at: connection.connected_at || Time.current)
    elsif connection.status == 'connected'
      connection.update!(status: :disconnected, connected_at: nil)
    end
  end

  # Evolution Go needs a moment to produce the first code; until then there is none
  def qr_code
    connection.client.qr_code.dig('data', 'qrcode').presence
  rescue EvolutionGo::Client::Error
    nil
  end
end
