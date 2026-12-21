# Sends the next message a tool left in the conversation's queue (AgentTools::Sender), as the
# n8n flows waited between sends so each arrived in order on WhatsApp: the PIX QR code image,
# then the PIX copy button. The next one is scheduled only after this one was sent, with the
# pause between balloons; when the queue is empty the AI's reply is free to go.
class AgentTools::PacedSendJob < ApplicationJob
  queue_as :default

  def perform(conversation_id)
    conversation = Conversation.find_by(id: conversation_id)
    item = Redis::Alfred.rpop(format(AgentTools::Sender::QUEUE_KEY, id: conversation_id))
    send_item(conversation, JSON.parse(item)) if conversation && item
  ensure
    next_or_free(conversation_id)
  end

  private

  def send_item(conversation, item)
    payload = item['payload']
    params = item['kind'] == 'qrcode' ? qr_code_params(payload) : text_params(payload)
    Messages::MessageBuilder.new(nil, conversation, params).perform if params
  end

  # Freed first, then started again if something is still queued: a message queued meanwhile
  # is never left behind
  def next_or_free(conversation_id)
    Redis::Alfred.delete(format(AgentTools::Sender::BUSY_KEY, id: conversation_id))
    return if Redis::Alfred.llen(format(AgentTools::Sender::QUEUE_KEY, id: conversation_id)).zero?

    pause = AiAgents::DeliveryJob.pause_ms(Conversation.find(conversation_id).account) / 1000.0
    AgentTools::Sender.start_chain(conversation_id, pause)
  end

  def qr_code_params(payload)
    blob = AgentTools::PixQrCode.new(payload['pix']).upload
    blob && { content: payload['caption'], private: false, attachments: [blob] }
  end

  def text_params(payload)
    { content: payload['content'], private: false, content_attributes: payload['content_attributes'] || {} }
  end
end
