# Turns a message of an unofficial WhatsApp session (see WhatsappQr::Event) into a Chatwoot
# message. Messages the customer sends become incoming; messages sent from the phone itself
# (or WhatsApp Web) become outgoing, so the conversation shows everything that was said.
class WhatsappQr::IncomingMessageService
  pattr_initialize [:inbox!, :message!]

  # A reconnect delivers what piled up while the session was away: older than this it is
  # history, not something to attend, and opens no conversation
  STALE_AFTER = 24.hours
  # Delivered this late, a message keeps the time it was sent
  LATE_AFTER = 1.minute

  def perform
    return if phone.blank? || source_id.blank? || stale? || inbox.messages.exists?(source_id: source_id)
    return if nothing_to_show?

    ActiveRecord::Base.transaction do
      contact_inbox = ContactInboxWithContactBuilder.new(
        inbox: inbox, source_id: phone, contact_attributes: { name: contact_name, phone_number: "+#{phone}" }
      ).perform
      create_message(conversation_for(contact_inbox), contact_inbox.contact)
    end
  end

  private

  def nothing_to_show?
    message[:text].blank? && message[:media].nil? && message[:location].nil? && reaction.nil?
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

  def sent_at
    message[:sent_at]
  end

  def stale?
    sent_at.present? && sent_at < STALE_AFTER.ago
  end

  # The time the message was sent, when it arrives late (never before its conversation began,
  # so reports don't get negative times); otherwise now
  def created_at_in(conversation)
    return unless sent_at.present? && sent_at < LATE_AFTER.ago

    [sent_at, conversation.created_at].compact.max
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
    record = conversation.messages.build(message_attributes(conversation, contact))
    attach_media(record) if message[:media]
    attach_location(record) if message[:location]
    record.save!
  end

  def message_attributes(conversation, contact)
    {
      account_id: inbox.account_id, inbox_id: inbox.id, content: reaction ? reaction[:emoji] : message[:text], source_id: source_id,
      message_type: from_me? ? :outgoing : :incoming, status: from_me? ? :delivered : :sent,
      sender: from_me? ? nil : contact, content_attributes: content_attributes, created_at: created_at_in(conversation)
    }
  end

  # The same location attachment as the official API, which the AI agents and the map read
  def attach_location(record)
    location = message[:location]
    record.attachments.new(
      account_id: inbox.account_id, file_type: :location, coordinates_lat: location[:latitude], coordinates_long: location[:longitude],
      fallback_title: [location[:name], location[:address]].compact_blank.join(', ').first(255)
    )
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
