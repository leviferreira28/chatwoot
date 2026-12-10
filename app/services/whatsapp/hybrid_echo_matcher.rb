# Meta echoes every message sent from the WhatsApp app side of a coexistence number,
# including the ones hybrid mode sent through the unofficial session. Such an echo is the
# message already in the conversation: it takes the echo's id (so Meta's statuses update it)
# instead of becoming a second copy. Echoes of messages typed on the phone match nothing
# and are created as usual.
class Whatsapp::HybridEchoMatcher
  MATCH_WINDOW = 10.minutes
  CANDIDATE_LIMIT = 20

  pattr_initialize [:conversation!, :source_id!, :content, :media]

  # True when the echo belongs to a hybrid message, which then carries its id
  def claim
    candidate = candidates.find { |message| same_message?(message) }
    return false if candidate.nil?

    candidate.update!(
      source_id: source_id,
      content_attributes: candidate.content_attributes.merge('hybrid_state' => 'sent')
    )
    true
  end

  private

  def candidates
    conversation.messages.outgoing.where(source_id: nil, created_at: MATCH_WINDOW.ago..)
                .order(:id).limit(CANDIDATE_LIMIT)
                .select { |message| message.content_attributes['hybrid_state'] == Whatsapp::HybridSendService::AWAITING_ECHO }
  end

  def same_message?(message)
    return false if media != message.attachments.any?

    normalize(message.outgoing_content) == normalize(content)
  end

  def normalize(text)
    text.to_s.squish
  end
end
