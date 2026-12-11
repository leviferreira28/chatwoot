# Deletes for everyone, on WhatsApp, a message an agent deleted in the chat
class WhatsappQr::RevokeMessageJob < ApplicationJob
  queue_as :high

  def perform(message_id)
    message = Message.find_by(id: message_id)
    connection = message&.inbox&.whatsapp_qr_connection
    return if connection.nil? || message.source_id.blank?

    phone = message.conversation.contact.phone_number.presence || message.conversation.contact_inbox.source_id
    connection.client.revoke(number: phone.to_s.gsub(/\D/, ''), message_id: message.source_id)
  rescue WhatsappQr::Error => e
    Rails.logger.warn("[WhatsApp QR] could not delete message #{message_id} on WhatsApp: #{e.message}")
  end
end
