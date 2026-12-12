# Fills the placeholders of the account's standard texts for one conversation, the same
# ones the dashboard fills (dashboard/helper/standardMessages.js): {saudacao},
# {nome_cliente}, {nome_atendente} and {protocolo}
class ConversationTools::StandardMessageRenderer
  PROTOCOL_ATTRIBUTE = 'protocolo'.freeze
  PROTOCOL_ID_DIGITS = 8
  AFTERNOON_HOUR = 12
  EVENING_HOUR = 18
  DEFAULT_TIME_ZONE = 'America/Bahia'.freeze

  pattr_initialize [:conversation!, :user!]

  def render(template)
    template.to_s
            .gsub('{saudacao}', greeting)
            .gsub('{nome_cliente}', customer_name)
            .gsub('{nome_atendente}', first_name(user.available_name))
            .gsub('{protocolo}', protocol)
            .gsub(' ,', ',')
            .gsub(/,\s*([!.?])/, '\1')
            .strip
  end

  private

  def greeting
    hour = Time.current.in_time_zone(time_zone).hour
    key = if hour < AFTERNOON_HOUR then 'morning'
          elsif hour < EVENING_HOUR then 'afternoon'
          else 'evening'
          end
    I18n.t("conversations.standard_messages.greetings.#{key}")
  end

  def time_zone
    ActiveSupport::TimeZone[conversation.account.reporting_timezone.to_s] || ActiveSupport::TimeZone[DEFAULT_TIME_ZONE]
  end

  # Customers saved only by their number have no name to greet them by
  def customer_name
    name = conversation.contact&.name.to_s
    name.match?(/\d{6,}/) ? '' : first_name(name)
  end

  def first_name(name)
    name.to_s.strip.split(/\s+/).first.to_s
  end

  def protocol
    custom = conversation.custom_attributes.to_h[PROTOCOL_ATTRIBUTE]
    return custom.to_s if custom.present?

    "#{conversation.created_at.in_time_zone(time_zone).strftime('%Y%m%d')}#{conversation.display_id.to_s.rjust(PROTOCOL_ID_DIGITS, '0')}"
  end
end
