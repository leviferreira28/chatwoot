# Sends a Chatwoot message through an unofficial WhatsApp session: the text, or each
# attachment with the text as the caption of the first one. Returns the WhatsApp id of the
# last message sent.
class WhatsappQr::MessageSender
  pattr_initialize [:connection!, :phone!, :message!]

  def perform
    attachments = message.attachments.to_a
    return client.send_text(number: number, text: Whatsapp::InteractiveMessage.new(message).text) if attachments.empty?

    attachments.each_with_index.map do |attachment, index|
      client.send_media(
        number: number, url: attachment.download_url, file_type: attachment.file_type,
        caption: (Whatsapp::InteractiveMessage.new(message).whatsapp_content if index.zero?), filename: attachment.file.filename.to_s
      )
    end.last
  end

  private

  def client
    @client ||= connection.client
  end

  def number
    phone.to_s.gsub(/\D/, '')
  end
end
