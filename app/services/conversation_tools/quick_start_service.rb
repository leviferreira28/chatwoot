# Starts a conversation by typing a phone number: finds the contact by the number (or
# creates it) and opens its conversation in the chosen inbox, with the agent or in the
# queue, optionally with a first message. A number another agent is serving is not started
# again: the agent is told who has it. The unofficial session of hybrid mode only carries the
# official inbox's messages, so conversations don't start on it.
class ConversationTools::QuickStartService
  PHONE_FORMAT = /\A\+[1-9]\d{7,14}\z/

  pattr_initialize [:account!, :inbox!, :user!, :phone!, :name, :team, :message, { status: 'open', keep_number: false }]

  def perform
    validate!
    taken = conversation_with_other_agent
    raise ConversationTools::TakenError, taken if taken

    conversation = ConversationTools::StartService.new(contact: contact, inbox: inbox, user: user, status: status, team: team).perform
    Messages::MessageBuilder.new(user, conversation, { content: message.strip }).perform if message.present?
    conversation
  end

  # The number as WhatsApp knows it (Whatsapp::PhoneFormat), unless the agent kept it as typed
  def e164
    @e164 ||= begin
      typed = "+#{phone.to_s.gsub(/\D/, '')}"
      keep_number ? typed : Whatsapp::PhoneFormat.new(account: account, phone: typed).for_whatsapp
    end
  end

  private

  def validate!
    raise ConversationTools::Error, I18n.t('errors.conversation_tools.invalid_phone') unless PHONE_FORMAT.match?(e164)
    raise ConversationTools::Error, I18n.t('errors.conversation_tools.hybrid_transport') if inbox.whatsapp_qr_connection&.hybrid_transport?

    valid_status = ConversationTools::StartService::STATUSES.include?(status)
    raise ConversationTools::Error, I18n.t('errors.conversation_tools.invalid_status') unless valid_status
    raise ConversationTools::Error, I18n.t('errors.conversation_tools.not_on_whatsapp') if not_on_whatsapp?
  end

  # On WhatsApp by QR code, the engine is asked whether the number has WhatsApp before the
  # conversation starts; only a clear "no" stops it. The official API can't be asked, so an
  # official inbox in hybrid mode asks its unofficial session; without one, a number with no
  # WhatsApp shows only when Meta refuses the message (Whatsapp::DeliveryError)
  def not_on_whatsapp?
    connection = number_check_connection
    return false unless connection

    WhatsappQr::Client.for(connection).on_whatsapp?(number: e164.delete('+')) == false
  end

  def number_check_connection
    channel = inbox.channel
    return channel.hybrid_transport_inbox&.whatsapp_qr_connection if channel.is_a?(Channel::Whatsapp) && channel.hybrid?

    inbox.whatsapp_qr_connection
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
