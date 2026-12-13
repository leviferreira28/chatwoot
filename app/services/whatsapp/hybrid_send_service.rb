# Hybrid mode: a session message of an official WhatsApp inbox goes out through the
# unofficial session on the same number, which is not bound to the 24 hour window. The
# message waits for Meta's echo of it, which proves WhatsApp's servers got it
# (Whatsapp::HybridEchoMatcher). Without the echo in CONFIRMATION_WAIT the official API sends
# it once (Whatsapp::HybridConfirmationJob). A session that refuses or doesn't confirm counts
# as a failure of Whatsapp::HybridTransportBreaker, which pauses it after repeated failures.
# Reactions have no echo the inbox reads, so the session's answer is their confirmation.
class Whatsapp::HybridSendService
  AWAITING_ECHO = 'awaiting_echo'.freeze
  OFFICIAL_FALLBACK = 'official_fallback'.freeze
  OFFICIAL_RESENT = 'official_resent'.freeze
  SENT = 'sent'.freeze
  TEXT_CONFIRMATION_WAIT = 20.seconds
  # Files, and texts with a link (the session builds the link preview first), take longer
  SLOW_CONFIRMATION_WAIT = 60.seconds
  LINK_PATTERN = %r{https?://}

  pattr_initialize [:message!]

  def perform
    return send_officially(I18n.t('errors.whatsapp.hybrid_paused')) unless transport_usable?

    sender = WhatsappQr::MessageSender.new(connection: transport_connection, phone: phone, message: message)
    transport_id = sender.perform
    await_confirmation(transport_id, sender.extra_transport_ids)
  rescue WhatsappQr::Error => e
    Rails.logger.warn "[WhatsApp hybrid] inbox=#{inbox.id} message=#{message.id} unofficial send failed: #{e.message}"
    breaker.record_failure
    send_officially(e.message)
  end

  # No echo in time: WhatsApp didn't confirm the message, so the official API sends it
  def resend_unconfirmed
    breaker.record_failure
    unless conversation.can_reply?
      message.update!(status: :failed, external_error: I18n.t('errors.whatsapp.hybrid_unconfirmed'))
      return
    end

    message_id = inbox.channel.send_message(phone, message)
    mark(OFFICIAL_RESENT)
    message.update!(source_id: message_id) if message_id.present?
  end

  private

  delegate :conversation, :inbox, to: :message

  # A disconnected or paused session is skipped while the official API can still send;
  # outside the 24 hour window the session is the only way out, so it is tried anyway
  def transport_usable?
    return true unless conversation.can_reply?

    transport_connection&.status == 'connected' && !breaker.paused?
  end

  def transport_inbox
    inbox.channel.hybrid_transport_inbox
  end

  def transport_connection
    transport_inbox.whatsapp_qr_connection
  end

  def breaker
    @breaker ||= Whatsapp::HybridTransportBreaker.new(inbox: transport_inbox)
  end

  def await_confirmation(transport_id, extra_transport_ids)
    return mark(SENT, hybrid_transport_id: transport_id) if Whatsapp::InteractiveMessage.new(message).reaction_target

    extra = extra_transport_ids.compact.presence
    mark(AWAITING_ECHO, { hybrid_transport_id: transport_id, hybrid_extra_transport_ids: extra }.compact)
    Whatsapp::HybridConfirmationJob.set(wait: confirmation_wait).perform_later(message)
  end

  def confirmation_wait
    message.attachments.any? || message.content.to_s.match?(LINK_PATTERN) ? SLOW_CONFIRMATION_WAIT : TEXT_CONFIRMATION_WAIT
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
    mark(OFFICIAL_FALLBACK, hybrid_fallback_reason: transport_error.to_s.truncate(200))
    message.update!(source_id: message_id) if message_id.present?
  end

  def mark(state, extra = {})
    message.update!(content_attributes: message.content_attributes.merge('hybrid_state' => state, **extra.stringify_keys))
  end
end
