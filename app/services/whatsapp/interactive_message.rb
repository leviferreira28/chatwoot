# Interactive WhatsApp messages written by agents: a link button (cta_url), a location,
# a request for the customer's location, a contact card, a reaction to a message and a PIX
# code with a copy button, kept in content_attributes['kz_interactive'].
# Buttons and lists are Chatwoot's own input_select. The official API sends the real
# interactive message; QR code sessions send the same information as text, except the PIX
# copy button and the contact card, which the engines can send.
class Whatsapp::InteractiveMessage
  PIX_REFERENCE_PREFIX = 'kzchat-'.freeze
  # EMV field of the PIX code with the receiver's name
  PIX_MERCHANT_NAME_FIELD = '59'.freeze

  pattr_initialize :message

  def interactive?
    data.present? || message.content_type == 'input_select'
  end

  # The WhatsApp id of the message an agent reacted to, for engines with a reaction call
  def reaction_target
    data['message_id'].presence if data['type'] == 'reaction'
  end

  # Name and phone of a contact card, for engines that send a real contact (vCard)
  def contact_card
    return unless data['type'] == 'contact' && data['phone'].present?

    { name: data['name'].presence || data['phone'].to_s, phone: data['phone'].to_s.gsub(/\D/, '') }
  end

  # A PIX message through an unofficial session: copy buttons don't show on customers' phones,
  # so it goes as two texts, the invoice and then only the code, easy to copy whole
  def pix_copy
    return unless data['type'] == 'pix' && data['code'].present?

    { text: pix_session_text, code: data['code'].to_s }
  end

  def cloud_body
    case data['type']
    when 'pix' then pix_order_details
    when 'cta_url' then interactive('cta_url', action: { name: 'cta_url', parameters: { display_text: data['label'], url: data['url'] } })
    when 'location_request' then interactive('location_request_message', action: { name: 'send_location' })
    when 'location' then { type: 'location', location: location_payload }
    when 'contact' then { type: 'contacts', contacts: [contact_payload] }
    when 'reaction' then { type: 'reaction', reaction: { message_id: data['message_id'], emoji: body } }
    end
  end

  def text
    return options_text if message.content_type == 'input_select'

    lines, separator = text_parts
    lines ? lines.compact_blank.join(separator) : whatsapp_content
  end

  # Text in WhatsApp formatting (**bold** -> *bold*). Official WhatsApp inboxes already
  # render it; QR code inboxes are API inboxes, whose content goes out as typed.
  def whatsapp_content
    content = message.outgoing_content
    return content if content.blank? || message.inbox.channel_type == 'Channel::Whatsapp'

    Messages::MarkdownRendererService.new(content, 'Channel::Whatsapp', nil).render
  end

  private

  # Lines of the plain-text version of each interactive type and how they are joined
  def text_parts
    case data['type']
    when 'cta_url' then [[body, "#{data['label']}: #{data['url']}"], "\n\n"]
    when 'location' then [[location_title, maps_url], "\n"]
    when 'contact' then [[data['name'], data['phone']], "\n"]
    # Without the official button the customer is told how to send where they are now
    when 'location_request' then [[body, I18n.t('whatsapp_qr.location_request_steps')], "\n\n"]
    end
  end

  def data
    @data ||= (message.content_attributes || {})['kz_interactive'].to_h.stringify_keys
  end

  def body
    whatsapp_content
  end

  def interactive(type, action:, text: body.presence || data['label'].to_s)
    { type: 'interactive', interactive: { type: type, body: { text: text }, action: action } }
  end

  # Text next to the PIX button, without the code: the button carries it. The message
  # content keeps the code for the agent and for plain-text sends.
  def pix_text
    data['body'].presence || body
  end

  # Text without a button to point at; older messages fall back to the button text, or to
  # the content without the code
  def pix_session_text
    data['text_body'].presence || data['body'].presence || body.to_s.sub(data['code'].to_s, '').strip
  end

  # Simplified order_details with the dynamic PIX code: WhatsApp shows the amount and a
  # "Copy Pix code" button. It needs the receiver's PIX key; without one the code goes as text.
  def pix_order_details
    setting = message.account.hubsoft_setting
    return if setting&.pix_key.blank? || data['code'].blank?

    interactive('order_details', text: pix_text.presence || data['code'], action: {
                  name: 'review_and_pay',
                  parameters: {
                    reference_id: "#{PIX_REFERENCE_PREFIX}#{message.id}", type: 'digital-goods', payment_type: 'br', currency: 'BRL',
                    total_amount: { value: (data['amount'].to_f * 100).round, offset: 100 },
                    payment_settings: [{ type: 'pix_dynamic_code', pix_dynamic_code: pix_dynamic_code(setting) }]
                  }
                })
  end

  def pix_dynamic_code(setting)
    {
      code: data['code'], merchant_name: pix_merchant_name.presence || message.account.name,
      key: setting.pix_key, key_type: setting.pix_key_type
    }
  end

  # The PIX code is a list of EMV fields: two-digit id, two-digit length, value
  def pix_merchant_name
    code = data['code'].to_s
    index = 0
    while index + 4 <= code.length
      id = code[index, 2]
      length = code[index + 2, 2].to_i
      return code[index + 4, length] if id == PIX_MERCHANT_NAME_FIELD

      index += 4 + length
    end
  end

  def location_payload
    { latitude: data['latitude'].to_f, longitude: data['longitude'].to_f, name: data['name'], address: data['address'] }.compact_blank
  end

  def contact_payload
    digits = data['phone'].to_s.gsub(/\D/, '')
    { name: { formatted_name: data['name'], first_name: data['name'] }, phones: [{ phone: "+#{digits}", wa_id: digits, type: 'CELL' }] }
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
