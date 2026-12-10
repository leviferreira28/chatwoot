# Outgoing messages of an unofficial WhatsApp inbox (an API inbox with a QR session). The
# number comes from the contact, since a conversation started in the dashboard has no
# phone as its source id.
class WhatsappQr::SendOnWhatsappQrService < Base::SendOnChannelService
  # The WhatsApp session of the engine drops for a moment now and then ("Connection
  # Closed") and comes back by itself; the message is sent again a little later instead of
  # failing. Timeouts are not retried: the engine may have sent it, and a retry would
  # deliver it twice.
  RETRY_DELAYS = [5.seconds, 20.seconds].freeze
  SESSION_DROPPED = /connection closed|connection failure|not connected/i

  private

  def channel_class
    Channel::Api
  end

  def perform_reply
    phone = contact.phone_number.presence || contact_inbox.source_id
    message_id = WhatsappQr::MessageSender.new(connection: inbox.whatsapp_qr_connection, phone: phone, message: message).perform
    message.update!(source_id: message_id) if message_id.present?
  rescue WhatsappQr::Error => e
    retry_later(e) || message.update!(status: :failed, external_error: e.message)
  end

  def retry_later(error)
    attempt = message.content_attributes['whatsapp_qr_send_attempt'].to_i
    return false unless SESSION_DROPPED.match?(error.message) && attempt < RETRY_DELAYS.size

    message.update!(content_attributes: message.content_attributes.merge('whatsapp_qr_send_attempt' => attempt + 1))
    SendReplyJob.set(wait: RETRY_DELAYS[attempt]).perform_later(message.id)
    true
  end
end
