# The conversation's protocol, the same one the dashboard shows (helper/conversationTimer.js):
# the one the bot saved in the 'protocolo' attribute, otherwise the opening date followed by
# the conversation number, e.g. 2026120900001042
class ConversationTools::Protocol
  ATTRIBUTE = 'protocolo'.freeze
  ID_DIGITS = 8
  DEFAULT_TIME_ZONE = 'America/Bahia'.freeze

  def self.for(conversation)
    custom = conversation.custom_attributes.to_h[ATTRIBUTE]
    return custom.to_s if custom.present?

    "#{conversation.created_at.in_time_zone(time_zone(conversation)).strftime('%Y%m%d')}#{conversation.display_id.to_s.rjust(ID_DIGITS, '0')}"
  end

  def self.time_zone(conversation)
    ActiveSupport::TimeZone[conversation.account.reporting_timezone.to_s] || ActiveSupport::TimeZone[DEFAULT_TIME_ZONE]
  end
end
