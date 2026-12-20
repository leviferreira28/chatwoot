# Fills the placeholders of the account's standard texts for one conversation, the same
# ones the dashboard fills (dashboard/helper/standardMessages.js): {saudacao},
# {nome_cliente}, {nome_atendente} and {protocolo}
class ConversationTools::StandardMessageRenderer
  AFTERNOON_HOUR = 12
  EVENING_HOUR = 18

  pattr_initialize [:conversation!, :user!]

  def render(template)
    template.to_s
            .gsub('{saudacao}', greeting)
            .gsub('{nome_cliente}', customer_name)
            .gsub('{nome_atendente}', first_name(user.available_name))
            .gsub('{protocolo}', ConversationTools::Protocol.for(conversation))
            .gsub(' ,', ',')
            .gsub(/,\s*([!.?])/, '\1')
            .strip
  end

  private

  def greeting
    hour = Time.current.in_time_zone(time_zone).hour
    key = if hour < AFTERNOON_HOUR
            'morning'
          elsif hour < EVENING_HOUR
            'afternoon'
          else
            'evening'
          end
    I18n.t("conversations.standard_messages.greetings.#{key}")
  end

  def time_zone
    ConversationTools::Protocol.time_zone(conversation)
  end

  # Customers saved only by their number have no name to greet them by
  def customer_name
    name = conversation.contact&.name.to_s
    name.match?(/\d{6,}/) ? '' : first_name(name)
  end

  def first_name(name)
    name.to_s.strip.split(/\s+/).first.to_s
  end
end
