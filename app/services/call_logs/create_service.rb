# Records a softphone call for the calls report and, when the number belongs to a contact,
# adds an activity to their latest conversation so the call shows up next to their chats.
class CallLogs::CreateService
  # Brazilian numbers may arrive with or without +55 and with or without the mobile 9,
  # so the last 8 digits identify the line
  PHONE_MATCH_DIGITS = 8

  pattr_initialize [:account!, :user!, :phone!, :direction!, :status!, :duration_seconds!, :started_at!]

  def perform
    call_log = CallLog.create!(
      account: account, user: user, contact: contact, conversation: conversation,
      phone: phone, direction: direction, status: status,
      duration_seconds: duration_seconds, started_at: started_at
    )
    create_activity if conversation
    call_log
  end

  def contact
    digits = phone.to_s.gsub(/\D/, '')
    return if digits.length < PHONE_MATCH_DIGITS

    @contact ||= account.contacts
                        .where(Contact.arel_table[:phone_number].matches("%#{digits.last(PHONE_MATCH_DIGITS)}"))
                        .order(last_activity_at: :desc)
                        .first
  end

  private

  def conversation
    return if contact.nil?

    @conversation ||= contact.conversations.order(last_activity_at: :desc).first
  end

  def create_activity
    conversation.messages.create!(
      account: account,
      inbox: conversation.inbox,
      message_type: :activity,
      content: activity_content
    )
  end

  def activity_content
    I18n.t(
      "call_logs.activity.#{direction}_#{status}",
      agent: user.available_name,
      phone: phone,
      duration: formatted_duration
    )
  end

  def formatted_duration
    seconds = duration_seconds.to_i
    format('%<minutes>02d:%<seconds>02d', minutes: seconds / 60, seconds: seconds % 60)
  end
end
