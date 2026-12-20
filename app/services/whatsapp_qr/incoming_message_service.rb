# Turns a message of an unofficial WhatsApp session (see WhatsappQr::Event) into a Chatwoot
# message. Messages the customer sends become incoming; messages sent from the phone itself
# (or WhatsApp Web) become outgoing, so the conversation shows everything that was said.
class WhatsappQr::IncomingMessageService
  # The echo of a message we sent can arrive before the send call returns its id
  OWN_SEND_WINDOW = 2.minutes

  pattr_initialize [:inbox!, :message!]

  def perform
    return if phone.blank? || source_id.blank? || inbox.messages.exists?(source_id: source_id)
    return if nothing_to_show?
    return if own_send_echo?

    ActiveRecord::Base.transaction do
      contact_inbox = ContactInboxWithContactBuilder.new(
        inbox: inbox, source_id: phone, contact_attributes: { name: contact_name, phone_number: "+#{phone}" }
      ).perform
      create_message(conversation_for(contact_inbox), contact_inbox.contact)
    end
  end

  private

  # Our own message still waiting for its id: the echo gives it the id instead of a copy
  def own_send_echo?
    return false unless from_me? && message[:text].present?

    pending = inbox.messages.where(source_id: nil, message_type: %i[outgoing template], content: message[:text])
                   .where(created_at: OWN_SEND_WINDOW.ago..).order(:created_at).first
    pending&.update!(source_id: source_id).present?
  end

  def nothing_to_show?
    message[:text].blank? && message[:media].nil? && reaction.nil?
  end

  def phone
    message[:phone]
  end

  def source_id
    message[:id]
  end

  def from_me?
    message[:from_me]
  end

  def contact_name
    from_me? || message[:push_name].blank? ? "+#{phone}" : message[:push_name]
  end

  def conversation_for(contact_inbox)
    conversations = contact_inbox.conversations
    existing = inbox.lock_to_single_conversation ? conversations.last : conversations.where.not(status: :resolved).last
    existing || Conversation.create!(
      account_id: inbox.account_id, inbox_id: inbox.id, contact_id: contact_inbox.contact_id, contact_inbox_id: contact_inbox.id
    )
  end

  # A reaction (the emoji, empty when removed) pointing at the message it reacts to, the
  # shape the conversation folds onto that bubble
  def reaction
    target = message.dig(:reaction, :target_id)
    target.present? ? message[:reaction] : nil
  end

  def content_attributes
    attributes = from_me? ? { external_echo: true } : {}
    attributes[:kz_interactive] = { type: 'reaction', message_id: reaction[:target_id] } if reaction
    attributes
  end

  def create_message(conversation, contact)
    record = conversation.messages.build(
      account_id: inbox.account_id, inbox_id: inbox.id, content: reaction ? reaction[:emoji] : message[:text], source_id: source_id,
      message_type: from_me? ? :outgoing : :incoming, status: from_me? ? :delivered : :sent,
      sender: from_me? ? nil : contact, content_attributes: content_attributes
    )
    attach_media(record) if message[:media]
    record.save!
  end

  def attach_media(record)
    media = message[:media]
    file = media_file(media)
    return if file.nil?

    record.attachments.new(
      account_id: inbox.account_id, file_type: media[:file_type],
      file: { io: file, filename: media[:filename], content_type: media[:mime_type] }
    )
  end

  def media_file(media)
    if media[:base64].present?
      StringIO.new(Base64.decode64(media[:base64]))
    elsif media[:url].present?
      Down.download(media[:url])
    end
  rescue Down::Error => e
    Rails.logger.warn "[WhatsApp QR] media download failed for #{source_id}: #{e.message}"
    nil
  end
end
