# Records a softphone call for the calls report and adds an activity to the open
# conversation it belongs to, so the call (answered or not) shows up next to the chats:
# the conversation the agent called from, otherwise the caller's latest open one. A call
# of a customer with no open conversation stays only in the report.
class CallLogs::CreateService
  # Brazilian numbers may arrive with or without +55 and with or without the mobile 9,
  # so the last 8 digits identify the line
  PHONE_MATCH_DIGITS = 8

  pattr_initialize [:account!, :user!, :phone!, :direction!, :status!, :duration_seconds!, :started_at!, :conversation_display_id]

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
    @conversation ||= chosen_conversation || latest_open_conversation
  end

  def chosen_conversation
    return if conversation_display_id.blank?

    account.conversations.where.not(status: :resolved).find_by(display_id: conversation_display_id)
  end

  def latest_open_conversation
    return if contact.nil?

    contact.conversations.where.not(status: :resolved).order(last_activity_at: :desc).first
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
