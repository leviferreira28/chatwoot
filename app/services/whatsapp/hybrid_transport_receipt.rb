# WhatsApp's server acknowledged messages the unofficial session sent (Evolution API reports
# the ack after answering the send): those of the official inboxes it carries (hybrid mode)
# still waiting are confirmed, so Whatsapp::HybridConfirmationJob never sends them again.
class Whatsapp::HybridTransportReceipt
  MATCH_WINDOW = 10.minutes
  CANDIDATE_LIMIT = 50

  pattr_initialize [:connection!, :transport_ids!]

  def perform
    return if transport_ids.blank?

    waiting_messages.each { |message| confirm(message) }
  end

  private

  def waiting_messages
    channels = Channel::Whatsapp.where(hybrid_transport_inbox_id: connection.inbox_id).select(:id)
    inbox_ids = Inbox.where(channel_type: Channel::Whatsapp.name, channel_id: channels).select(:id)
    Message.where(inbox_id: inbox_ids, message_type: %i[outgoing template], created_at: MATCH_WINDOW.ago..)
           .reorder(id: :desc).limit(CANDIDATE_LIMIT)
           .select { |message| awaiting?(message) && transport_ids.include?(message.content_attributes['hybrid_transport_id']) }
  end

  def awaiting?(message)
    message.content_attributes['hybrid_state'] == Whatsapp::HybridSendService::AWAITING_ECHO
  end

  # Under the row lock: the confirmation job may be taking the same message to resend it
  def confirm(message)
    confirmed = message.with_lock do
      next false unless awaiting?(message)

      message.update!(content_attributes: message.content_attributes.merge('hybrid_state' => Whatsapp::HybridSendService::CONFIRMED))
    end
    Whatsapp::HybridTransportBreaker.new(inbox: connection.inbox).record_success if confirmed
  end
end
