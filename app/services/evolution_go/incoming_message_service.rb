# Turns a message event of an unofficial WhatsApp session into a Chatwoot message.
# Messages the customer sends become incoming; messages sent from the phone itself (or
# WhatsApp Web) become outgoing, so the conversation shows everything that was said.
# Group chats are not handled.
class EvolutionGo::IncomingMessageService
  MEDIA_MESSAGES = {
    'imageMessage' => :image, 'stickerMessage' => :image, 'videoMessage' => :video,
    'audioMessage' => :audio, 'documentMessage' => :file
  }.freeze

  pattr_initialize [:inbox!, :data!]

  def perform
    return if phone.blank? || info['IsGroup']
    return if source_id.blank? || inbox.messages.exists?(source_id: source_id)
    return if content.blank? && media_key.nil?

    ActiveRecord::Base.transaction do
      contact_inbox = ContactInboxWithContactBuilder.new(
        inbox: inbox, source_id: phone, contact_attributes: { name: contact_name, phone_number: "+#{phone}" }
      ).perform
      create_message(conversation_for(contact_inbox), contact_inbox.contact)
    end
  end

  private

  def info
    data['Info'] || {}
  end

  def payload
    data['Message'] || {}
  end

  def from_me?
    info['IsFromMe'] == true
  end

  def source_id
    info['ID']
  end

  # The other side of a 1:1 chat; Evolution Go may put the phone address in an "Alt" field
  # when the chat comes as a LID
  def phone
    @phone ||= info.values_at('Chat', 'SenderAlt', 'RecipientAlt').filter_map { |jid| EvolutionGo::Jid.phone(jid) }.first
  end

  def contact_name
    from_me? || info['PushName'].blank? ? "+#{phone}" : info['PushName']
  end

  def media_key
    @media_key ||= MEDIA_MESSAGES.keys.find { |key| payload[key].present? }
  end

  def media
    payload[media_key] || {}
  end

  def content
    payload['conversation'].presence || payload.dig('extendedTextMessage', 'text').presence || media['caption'].presence
  end

  def conversation_for(contact_inbox)
    conversations = contact_inbox.conversations
    existing = inbox.lock_to_single_conversation ? conversations.last : conversations.where.not(status: :resolved).last
    existing || Conversation.create!(
      account_id: inbox.account_id, inbox_id: inbox.id, contact_id: contact_inbox.contact_id, contact_inbox_id: contact_inbox.id
    )
  end

  def create_message(conversation, contact)
    message = conversation.messages.build(
      account_id: inbox.account_id, inbox_id: inbox.id, content: content, source_id: source_id,
      message_type: from_me? ? :outgoing : :incoming, status: from_me? ? :delivered : :sent,
      sender: from_me? ? nil : contact, content_attributes: from_me? ? { external_echo: true } : {}
    )
    attach_media(message) if media_key
    message.save!
  end

  def attach_media(message)
    file = media_file
    return if file.nil?

    message.attachments.new(
      account_id: inbox.account_id, file_type: MEDIA_MESSAGES[media_key],
      file: { io: file, filename: media_filename, content_type: media_mime_type }
    )
  end

  # Evolution Go sends the file inline (base64) or, with its own storage on, as a link
  def media_file
    if payload['base64'].present?
      StringIO.new(Base64.decode64(payload['base64']))
    elsif payload['mediaUrl'].present?
      Down.download(payload['mediaUrl'])
    end
  rescue Down::Error => e
    Rails.logger.warn "[EvolutionGo] media download failed for #{source_id}: #{e.message}"
    nil
  end

  def media_mime_type
    (media['mimetype'].presence || payload['mimetype'].presence || 'application/octet-stream').split(';').first
  end

  def media_filename
    media['fileName'].presence || "#{source_id}#{Rack::Mime::MIME_TYPES.invert[media_mime_type]}"
  end
end
