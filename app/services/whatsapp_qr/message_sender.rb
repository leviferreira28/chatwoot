# Sends a Chatwoot message through an unofficial WhatsApp session: a reaction, a contact card, a PIX code
# (the invoice text, then the code alone), the text, or each attachment with the text as the caption of the first
# one. A reply quotes the message it answers, as in WhatsApp. Returns the WhatsApp id of the last message sent;
# extra_transport_ids has the ids of the other messages it took, whose echoes are not new messages.
class WhatsappQr::MessageSender
  WAMID_PREFIX = 'wamid.'.freeze
  # The WhatsApp message id inside a wamid: the last long run of letters and digits
  SESSION_ID_PATTERN = /[0-9A-Za-z]{12,}/

  pattr_initialize [:connection!, :phone!, :message!]

  def extra_transport_ids
    @extra_transport_ids || []
  end

  def perform
    return send_reaction if interactive.reaction_target
    return send_pix_copy if interactive.pix_copy
    return send_contact if interactive.contact_card && client.respond_to?(:send_contact)

    attachments = message.attachments.to_a
    return client.send_text(number: number, text: interactive.text, quoted: quoted) if attachments.empty?

    send_attachments(attachments)
  end

  private

  def interactive
    @interactive ||= Whatsapp::InteractiveMessage.new(message)
  end

  def send_attachments(attachments)
    attachments.each_with_index.map do |attachment, index|
      media = {
        url: attachment.download_url, file_type: attachment.file_type,
        caption: (interactive.whatsapp_content if index.zero?), filename: attachment.file.filename.to_s
      }
      client.send_media(number: number, media: media, quoted: (quoted if index.zero?))
    end.last
  end

  def send_reaction
    target = interactive.reaction_target
    client.send_reaction(number: number, message_id: session_message_id(target), from_me: sent_by_us?(target), emoji: message.content.to_s)
  end

  def send_pix_copy
    pix = interactive.pix_copy
    @extra_transport_ids = [client.send_text(number: number, text: pix[:text], quoted: quoted)] if pix[:text].present?
    client.send_text(number: number, text: pix[:code])
  end

  def send_contact
    card = interactive.contact_card
    client.send_contact(number: number, full_name: card[:name], phone: card[:phone])
  end

  def quoted
    reply_to = message.content_attributes['in_reply_to_external_id']
    return if reply_to.blank?

    { id: session_message_id(reply_to), from_me: sent_by_us?(reply_to) }
  end

  # Messages that came through the official API keep Meta's wamid, the base64 of the chat
  # and the WhatsApp message id; the session knows the message by that inner id
  def session_message_id(source_id)
    return source_id unless source_id.to_s.start_with?(WAMID_PREFIX)

    Base64.decode64(source_id.delete_prefix(WAMID_PREFIX)).scan(SESSION_ID_PATTERN).last || source_id
  end

  def sent_by_us?(source_id)
    message.conversation.messages.where(source_id: source_id).where.not(message_type: :incoming).exists?
  end

  def client
    @client ||= connection.client
  end

  def number
    phone.to_s.gsub(/\D/, '')
  end
end
