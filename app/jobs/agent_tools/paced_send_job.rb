# A message a tool sends a few seconds after the previous one, as the n8n flows waited between
# sends so each arrived in order on WhatsApp (the PDF takes a moment to upload): the PIX QR
# code image, then the PIX copy button.
class AgentTools::PacedSendJob < ApplicationJob
  queue_as :default

  def perform(conversation_id, kind, payload)
    conversation = Conversation.find_by(id: conversation_id)
    return if conversation.nil?

    params = kind == 'qrcode' ? qr_code_params(payload) : text_params(payload)
    Messages::MessageBuilder.new(nil, conversation, params).perform if params
  end

  private

  def qr_code_params(payload)
    blob = AgentTools::PixQrCode.new(payload['pix']).upload
    blob && { content: payload['caption'], private: false, attachments: [blob] }
  end

  def text_params(payload)
    { content: payload['content'], private: false, content_attributes: payload['content_attributes'] || {} }
  end
end
