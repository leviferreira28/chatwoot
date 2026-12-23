# Warns when a WhatsApp QR session drops by itself for more than a minute ("lost") or connects
# again after such a drop ("back"):
# a notice in the dashboard of the administrators and of who works the inbox, and, when it is
# lost, an e-mail to the administrators. The banner on top of the dashboard stays while lost.
class WhatsappQr::StatusAlertJob < ApplicationJob
  queue_as :default

  EVENT = 'whatsapp_qr.status_changed'.freeze

  # lost_at: the drop this "lost" alert is for; it is skipped when the session came back meanwhile
  def perform(connection_id, change, lost_at = nil)
    connection = WhatsappQrConnection.find_by(id: connection_id)
    return if connection.nil?
    return if lost_at && connection.lost_at&.to_i != lost_at

    inbox = connection.inbox
    ActionCableBroadcastJob.perform_later(tokens(connection), EVENT, payload(connection, inbox, change))
    email_administrators(connection, inbox) if change == 'lost'
  end

  private

  def tokens(connection)
    users = connection.account.administrators.to_a + connection.inbox.members.to_a
    users.uniq.map(&:pubsub_token)
  end

  def payload(connection, inbox, change)
    { account_id: connection.account_id, inbox_id: inbox.id, inbox_name: inbox.name, phone_number: connection.phone_number,
      change: change, lost_at: connection.lost_at&.to_i }
  end

  # The mailer runs in its own job, so the account goes with it (the mailer sets it as current)
  def email_administrators(connection, inbox)
    mailer = AdministratorNotifications::WhatsappQrMailer.with(account: connection.account)
    mailer.session_lost(inbox, connection.phone_number).deliver_later
  end
end
