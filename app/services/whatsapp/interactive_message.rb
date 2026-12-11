# Interactive WhatsApp messages written by agents: a link button (cta_url), a location,
# a request for the customer's location and a reaction to a message, kept in content_attributes['kz_interactive'].
# Buttons and lists are Chatwoot's own input_select. The official API sends the real
# interactive message; QR code sessions send the same information as text.
class Whatsapp::InteractiveMessage
  pattr_initialize :message

  def interactive?
    data.present? || message.content_type == 'input_select'
  end

  # The WhatsApp id of the message an agent reacted to, for engines with a reaction call
  def reaction_target
    data['message_id'].presence if data['type'] == 'reaction'
  end

  def cloud_body
    case data['type']
    when 'cta_url' then interactive('cta_url', action: { name: 'cta_url', parameters: { display_text: data['label'], url: data['url'] } })
    when 'location_request' then interactive('location_request_message', action: { name: 'send_location' })
    when 'location' then { type: 'location', location: location_payload }
    when 'reaction' then { type: 'reaction', reaction: { message_id: data['message_id'], emoji: body } }
    end
  end

  def text
    return options_text if message.content_type == 'input_select'

    case data['type']
    when 'cta_url' then [body, "#{data['label']}: #{data['url']}"].compact_blank.join("\n\n")
    when 'location' then [location_title, maps_url].compact_blank.join("\n")
    else whatsapp_content
    end
  end

  # Text in WhatsApp formatting (**bold** -> *bold*). Official WhatsApp inboxes already
  # render it; QR code inboxes are API inboxes, whose content goes out as typed.
  def whatsapp_content
    content = message.outgoing_content
    return content if content.blank? || message.inbox.channel_type == 'Channel::Whatsapp'

    Messages::MarkdownRendererService.new(content, 'Channel::Whatsapp', nil).render
  end

  private

  def data
    @data ||= (message.content_attributes || {})['kz_interactive'].to_h.stringify_keys
  end

  def body
    whatsapp_content
  end

  def interactive(type, action:)
    { type: 'interactive', interactive: { type: type, body: { text: body.presence || data['label'].to_s }, action: action } }
  end

  def location_payload
    { latitude: data['latitude'].to_f, longitude: data['longitude'].to_f, name: data['name'], address: data['address'] }.compact_blank
  end

  def location_title
    [data['name'], data['address']].compact_blank.join(' - ')
  end

  def maps_url
    "https://maps.google.com/?q=#{data['latitude']},#{data['longitude']}"
  end

  def options_text
    items = Array(message.content_attributes['items'])
    lines = items.each_with_index.map { |item, index| "#{index + 1}. #{item['title'] || item[:title]}" }
    [message.outgoing_content, lines.join("\n")].compact_blank.join("\n\n")
  end
end
