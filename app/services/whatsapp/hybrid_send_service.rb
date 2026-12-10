# Hybrid mode: a session message of an official WhatsApp inbox goes out through the
# unofficial session on the same number, which is not bound to the 24 hour window. The
# message is marked as waiting for Meta's echo of it, so the echo is matched to it instead
# of showing up again (Whatsapp::HybridEchoMatcher). When the unofficial session cannot send,
# the official API sends it instead, inside the 24 hour window.
class Whatsapp::HybridSendService
  AWAITING_ECHO = 'awaiting_echo'.freeze
  OFFICIAL_FALLBACK = 'official_fallback'.freeze

  pattr_initialize [:message!]

  def perform
    transport_id = EvolutionGo::MessageSender.new(connection: transport_connection, phone: phone, message: message).perform
    mark(AWAITING_ECHO, hybrid_transport_id: transport_id)
  rescue EvolutionGo::Client::Error => e
    Rails.logger.warn "[WhatsApp hybrid] inbox=#{inbox.id} message=#{message.id} unofficial send failed: #{e.message}"
    send_officially(e.message)
  end

  private

  delegate :conversation, :inbox, to: :message

  def transport_connection
    inbox.channel.hybrid_transport_inbox.evolution_go_connection
  end

  def phone
    conversation.contact_inbox.source_id
  end

  def send_officially(transport_error)
    unless conversation.can_reply?
      message.update!(status: :failed, external_error: I18n.t('errors.whatsapp.hybrid_unavailable', error: transport_error))
      return
    end

    message_id = inbox.channel.send_message(phone, message)
    mark(OFFICIAL_FALLBACK)
    message.update!(source_id: message_id) if message_id.present?
  end

  def mark(state, extra = {})
    message.update!(content_attributes: message.content_attributes.merge('hybrid_state' => state, **extra.stringify_keys))
  end
end
