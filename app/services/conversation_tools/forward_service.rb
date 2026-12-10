# Forwards messages of a conversation to other contacts: each contact gets the texts and
# files in the same order, in its open conversation of the inbox (or a new one)
class ConversationTools::ForwardService
  MAX_MESSAGES = 20
  MAX_CONTACTS = 10

  pattr_initialize [:conversation!, :user!, :message_ids!, :contact_ids!, :inbox!]

  def perform
    raise ConversationTools::Error, I18n.t('errors.conversation_tools.no_messages') if messages.empty?

    contacts.map do |contact|
      target = ConversationTools::StartService.new(contact: contact, inbox: inbox, user: user).perform
      messages.each { |message| copy(message, target) }
      target
    end
  end

  private

  def messages
    @messages ||= conversation.messages.where(id: Array(message_ids).first(MAX_MESSAGES))
                              .where(message_type: %i[incoming outgoing]).includes(attachments: { file_attachment: :blob })
                              .order(:created_at).to_a
  end

  def contacts
    conversation.account.contacts.where(id: Array(contact_ids).first(MAX_CONTACTS))
  end

  def copy(message, target)
    copy = target.messages.new(
      account_id: target.account_id, inbox_id: target.inbox_id, message_type: :outgoing, sender: user,
      content: message.content, content_attributes: { 'forwarded_from_message_id' => message.id }
    )
    message.attachments.each do |attachment|
      next unless attachment.file.attached?

      copy.attachments.new(account_id: target.account_id, file_type: attachment.file_type, file: attachment.file.blob)
    end
    copy.save!
  end
end
