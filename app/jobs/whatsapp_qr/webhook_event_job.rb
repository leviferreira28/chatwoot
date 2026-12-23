class WhatsappQr::WebhookEventJob < ApplicationJob
  queue_as :high
  # The payload has the customer's messages and, from some engines, the instance's key
  self.log_arguments = false

  def perform(connection_id, payload)
    connection = WhatsappQrConnection.find_by(id: connection_id)
    # Paused with its inbox inactive: nothing it reports is taken, not even "connected"
    return if connection.nil? || connection.status == 'paused'

    handle(connection, connection.client.parse_event(payload))
  end

  private

  def handle(connection, event)
    case event.kind
    when :message then receive_message(connection, event.message)
    when :revoked then mark_revoked(connection, event.message[:id])
    when :receipt then Whatsapp::HybridTransportReceipt.new(connection: connection, transport_ids: event.message[:ids]).perform
    when :connected then mark_connected(connection, event)
    when :disconnected then connection.update!(status: :disconnected, connected_at: nil)
    end
  end

  def mark_revoked(connection, message_id)
    connection.inbox.messages.find_by(source_id: message_id)&.mark_deleted!
  end

  def mark_connected(connection, event)
    connection.update!(status: :connected, connected_at: connection.connected_at || Time.current,
                       phone_number: event.phone_number || connection.phone_number)
  end

  # As the transport of an official inbox (hybrid mode), or just on the number of an active
  # official inbox, the session receives the same messages the official number does; the
  # official inbox keeps them, so here they are dropped (no second conversation), except that
  # the session's copy of a message it sent confirms it
  def receive_message(connection, message)
    return confirm_own_message(connection, message) if connection.hybrid_transport? || connection.official_line_active?

    WhatsappQr::IncomingMessageService.new(inbox: connection.inbox, message: message).perform
  end

  # The session's own copy of a message it sent proves WhatsApp has it, like a receipt
  def confirm_own_message(connection, message)
    return unless message[:from_me] && message[:id].present?

    Whatsapp::HybridTransportReceipt.new(connection: connection, transport_ids: [message[:id]]).perform
  end
end
