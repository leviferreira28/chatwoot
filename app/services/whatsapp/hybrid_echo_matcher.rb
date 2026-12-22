# Meta echoes every message sent from the WhatsApp app side of a coexistence number,
# including the ones hybrid mode sent through the unofficial session. Such an echo is the
# message already in the conversation: it takes the echo's id (so Meta's statuses update it)
# instead of becoming a second copy. Echoes of messages typed on the phone match nothing
# and are created as usual.
#
# The echo is found by the session's message id, which Meta's wamid carries inside it, and
# otherwise by its text. A late echo of a message the official API already resent is only
# swallowed, so the conversation doesn't show it twice.
#
# The message may sit in a conversation that was resolved right after it (a farewell sent
# while closing), so every conversation of the contact in the inbox is searched, before any
# new conversation would be opened for the echo.
class Whatsapp::HybridEchoMatcher
  MATCH_WINDOW = 10.minutes
  CANDIDATE_LIMIT = 20
  WAITING_STATES = [Whatsapp::HybridSendService::AWAITING_ECHO, Whatsapp::HybridSendService::CONFIRMED].freeze
  RESENT_STATES = ['resending', Whatsapp::HybridSendService::OFFICIAL_RESENT].freeze

  pattr_initialize [:inbox!, :conversations!, :source_id!, :content, :media]

  # True when the echo belongs to a hybrid message
  def claim
    # A hybrid message sent as two (a PIX invoice, then its code) keeps the second one's id;
    # the first one's echo is only swallowed, whether it comes before or after
    return true if recent_messages.any? { |message| carries_extra_transport_id?(message) }

    candidate = find_candidate
    return false if candidate.nil?

    if RESENT_STATES.include?(candidate.content_attributes['hybrid_state'])
      candidate.update!(content_attributes: candidate.content_attributes.merge('hybrid_late_echo' => true))
    else
      candidate.update!(source_id: source_id, content_attributes: candidate.content_attributes.merge('hybrid_state' => 'sent'))
      record_transport_success
    end
    true
  end

  private

  def find_candidate
    messages = candidates
    messages.find { |message| carries_transport_id?(message) } ||
      messages.find { |message| waiting?(message) && same_message?(message) }
  end

  def recent_messages
    # Automatic messages (out-of-office, greeting) are templates and go out the same way. The
    # newest ones (the echo comes seconds after the send; reorder beats Message's default scope),
    # checked oldest first
    @recent_messages ||= Message.where(message_type: %i[outgoing template])
                                .where(conversation_id: conversations.select(:id), created_at: MATCH_WINDOW.ago..)
                                .reorder(id: :desc).limit(CANDIDATE_LIMIT).to_a.reverse
  end

  def candidates
    recent_messages.select do |message|
      (WAITING_STATES + RESENT_STATES).include?(message.content_attributes['hybrid_state'])
    end
  end

  def waiting?(message)
    WAITING_STATES.include?(message.content_attributes['hybrid_state'])
  end

  # A wamid is the base64 of the chat and the WhatsApp message id
  def carries_transport_id?(message)
    transport_id = message.content_attributes['hybrid_transport_id'].to_s
    transport_id.present? && decoded_source_id.include?(transport_id)
  end

  def carries_extra_transport_id?(message)
    Array(message.content_attributes['hybrid_extra_transport_ids']).any? do |transport_id|
      transport_id.present? && decoded_source_id.include?(transport_id.to_s)
    end
  end

  def decoded_source_id
    @decoded_source_id ||= Base64.decode64(source_id.to_s.delete_prefix('wamid.'))
  end

  def same_message?(message)
    return false if media != message.attachments.any?
    # A file with no caption has no text to compare: the oldest waiting file is the one
    return true if media && normalize(message.outgoing_content).blank?

    normalize(message.outgoing_content) == normalize(content)
  end

  # WhatsApp marks bold and italic its own way (our "*" may come back as "_"): compare the words
  def normalize(text)
    text.to_s.delete('*_~').squish
  end

  def record_transport_success
    transport_inbox = inbox.channel.hybrid_transport_inbox
    Whatsapp::HybridTransportBreaker.new(inbox: transport_inbox).record_success if transport_inbox
  end
end
