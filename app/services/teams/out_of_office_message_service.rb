# Tells the customer that the conversation's team is closed (outside its weekly hours or
# on a holiday). Sent at most once per conversation every SENT_TTL, so a customer who
# keeps writing overnight gets a single reply.
class Teams::OutOfOfficeMessageService
  SENT_TTL = 12.hours
  # Don't interrupt a person who is still talking to the customer at closing time (the AI's
  # or a bot's last reply, e.g. "I'll pass you to the team", doesn't count)
  RECENT_AGENT_REPLY_WINDOW = 5.minutes

  pattr_initialize [:conversation!]

  def perform
    return unless applicable?
    return unless Redis::Alfred.set(sent_key, 1, nx: true, ex: SENT_TTL.to_i)

    conversation.messages.create!(
      account_id: conversation.account_id,
      inbox_id: conversation.inbox_id,
      message_type: :template,
      content: team.out_of_office_message
    )
  end

  private

  delegate :team, to: :conversation

  def applicable?
    return false if team.blank? || team.out_of_office_message.blank?
    return false unless conversation_waiting?
    return false if agent_replied_recently?

    team.closed_at?
  end

  # An open conversation of a customer who wrote, not a campaign, in a channel not already
  # sending its own out-of-office reply
  def conversation_waiting?
    conversation.open? && conversation.campaign.blank? && !conversation.inbox.out_of_office? &&
      conversation.last_incoming_message.present?
  end

  def agent_replied_recently?
    conversation.messages.outgoing.where(private: false, sender_type: 'User')
                .exists?(['created_at > ?', RECENT_AGENT_REPLY_WINDOW.ago])
  end

  def sent_key
    format('TEAM_OUT_OF_OFFICE_SENT::%<conversation_id>d', conversation_id: conversation.id)
  end
end
