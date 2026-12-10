# The contact's entry in an inbox, created when missing. QR code WhatsApp inboxes are API
# inboxes that send to the phone number, so their entry uses the phone digits.
class ConversationTools::ContactInboxFinder
  pattr_initialize [:contact!, :inbox!]

  def perform
    existing = ContactInbox.find_by(contact: contact, inbox: inbox)
    return existing if existing

    ContactInboxBuilder.new(contact: contact, inbox: inbox, source_id: source_id).perform ||
      raise(ConversationTools::Error, I18n.t('errors.conversation_tools.no_phone'))
  rescue ActionController::ParameterMissing
    raise ConversationTools::Error, I18n.t('errors.conversation_tools.no_phone')
  end

  private

  def source_id
    return unless inbox.whatsapp_qr_connection
    raise ConversationTools::Error, I18n.t('errors.conversation_tools.no_phone') if contact.phone_number.blank?

    contact.phone_number.delete('+')
  end
end
