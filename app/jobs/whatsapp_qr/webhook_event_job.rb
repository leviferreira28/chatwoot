class WhatsappQr::WebhookEventJob < ApplicationJob
  queue_as :high

  def perform(connection_id, payload)
    connection = WhatsappQrConnection.find_by(id: connection_id)
    # Paused with its inbox inactive: nothing it reports is taken, not even "connected"
    return if connection.nil? || connection.status == 'paused'

    event = connection.client.parse_event(payload)
    case event.kind
    when :message then receive_message(connection, event.message)
    when :revoked then connection.inbox.messages.find_by(source_id: event.message[:id])&.mark_deleted!
    when :receipt then Whatsapp::HybridTransportReceipt.new(connection: connection, transport_ids: event.message[:ids]).perform
    when :connected
      connection.update!(status: :connected, connected_at: connection.connected_at || Time.current,
                         phone_number: event.phone_number || connection.phone_number)
    when :disconnected then connection.update!(status: :disconnected, connected_at: nil)
    end
  end

  private

  # As the transport of an official inbox (hybrid mode) the session receives the same
  # messages the official number does; the official inbox keeps them, so here they are dropped,
  # except that the session's copy of a message it sent confirms it
  def receive_message(connection, message)
    return confirm_own_message(connection, message) if connection.hybrid_transport?

    WhatsappQr::IncomingMessageService.new(inbox: connection.inbox, message: message).perform
  end

  # The session's own copy of a message it sent proves WhatsApp has it, like a receipt
  def confirm_own_message(connection, message)
    return unless message[:from_me] && message[:id].present?

    Whatsapp::HybridTransportReceipt.new(connection: connection, transport_ids: [message[:id]]).perform
  end
end
