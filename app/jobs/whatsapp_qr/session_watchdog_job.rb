# Every 5 minutes: asks the engine whether each connected WhatsApp QR session is still logged
# in. The disconnection webhook can be lost (engine down or restarting), so two failed checks
# in a row mark the session as dropped, which warns the inbox's people (WhatsappQr::StatusAlertJob).
class WhatsappQr::SessionWatchdogJob < ApplicationJob
  queue_as :scheduled_jobs

  FAILURES_TO_DROP = 2
  FAILURE_TTL = 30.minutes

  def perform
    WhatsappQrConnection.where(status: 'connected').find_each { |connection| check(connection) }
  end

  private

  def check(connection)
    return Rails.cache.delete(failure_key(connection)) if logged_in?(connection)

    failures = Rails.cache.increment(failure_key(connection), 1, expires_in: FAILURE_TTL).to_i
    return if failures < FAILURES_TO_DROP

    Rails.cache.delete(failure_key(connection))
    connection.update!(status: :disconnected, connected_at: nil)
  end

  def logged_in?(connection)
    connection.client.logged_in?
  rescue WhatsappQr::Error => e # the engine is unreachable: messages are not flowing either
    Rails.logger.warn("[WHATSAPP_QR] watchdog could not reach the session of inbox #{connection.inbox_id}: #{e.message}")
    false
  end

  def failure_key(connection)
    "whatsapp_qr:watchdog_failures:#{connection.id}"
  end
end
