# Starts a conversation by typing a phone number: finds the contact by the number (or
# creates it) and opens its conversation in the chosen inbox
class ConversationTools::QuickStartService
  PHONE_FORMAT = /\A\+[1-9]\d{7,14}\z/

  pattr_initialize [:account!, :inbox!, :user!, :phone!, :name, { resolved: false }]

  def perform
    raise ConversationTools::Error, I18n.t('errors.conversation_tools.invalid_phone') unless PHONE_FORMAT.match?(e164)

    ConversationTools::StartService.new(contact: contact, inbox: inbox, user: user, resolved: resolved).perform
  end

  private

  def e164
    @e164 ||= "+#{phone.to_s.gsub(/\D/, '')}"
  end

  def contact
    account.contacts.find_by(phone_number: e164) ||
      account.contacts.create!(name: name.presence || e164, phone_number: e164)
  end
end
