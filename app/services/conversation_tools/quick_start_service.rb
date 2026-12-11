# Starts a conversation by typing a phone number: finds the contact by the number (or
# creates it) and opens its conversation in the chosen inbox. A number another agent is
# serving is not started again: the agent is told who has it.
class ConversationTools::QuickStartService
  PHONE_FORMAT = /\A\+[1-9]\d{7,14}\z/

  pattr_initialize [:account!, :inbox!, :user!, :phone!, :name, { resolved: false }]

  def perform
    raise ConversationTools::Error, I18n.t('errors.conversation_tools.invalid_phone') unless PHONE_FORMAT.match?(e164)

    taken = conversation_with_other_agent
    raise ConversationTools::TakenError, taken if taken

    ConversationTools::StartService.new(contact: contact, inbox: inbox, user: user, resolved: resolved).perform
  end

  private

  def e164
    @e164 ||= "+#{phone.to_s.gsub(/\D/, '')}"
  end

  def contact
    @contact ||= account.contacts.find_by(phone_number: e164) ||
                 account.contacts.create!(name: name.presence || e164, phone_number: e164)
  end

  # An open or pending conversation of the number, in any inbox, with another agent
  def conversation_with_other_agent
    existing = account.contacts.find_by(phone_number: e164)
    return if existing.nil?

    existing.conversations.where(status: %i[open pending]).where.not(assignee_id: [nil, user.id])
            .includes(:assignee).order(last_activity_at: :desc).first
  end
end
