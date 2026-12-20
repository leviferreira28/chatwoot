# Messages a tool sends to the customer, and the activity line the team sees, in the
# conversation of the call. In a simulation nothing is sent: the texts are collected so
# the Tools screen can show what would have gone. A paced message goes PACE seconds after
# the previous one (AgentTools::PacedSendJob), and the AI's own reply waits for the last of
# them (BUSY_KEY, read by AiAgents::Delivery).
class AgentTools::Sender
  # The first paced message waits for the PDF (Chatwoot sends attachments 2 s later, then uploads)
  FIRST_PACE = 5
  PACE = 3
  BUSY_KEY = 'ai_agents:busy_until:%<id>d'.freeze

  attr_reader :previews

  def initialize(context)
    @context = context
    @previews = []
    @offset = 0
  end

  # kind "qrcode" ({ 'pix', 'caption' }) or "text" ({ 'content', 'content_attributes' })
  def paced(kind, payload, preview)
    return previews << preview if sending_disabled?

    @offset += @offset.zero? ? FIRST_PACE : PACE
    AgentTools::PacedSendJob.set(wait: @offset.seconds).perform_later(conversation.id, kind, payload)
    busy_until = Time.current.to_i + @offset + PACE
    Redis::Alfred.set(format(BUSY_KEY, id: conversation.id), busy_until, ex: @offset + PACE + 60)
  end

  def text(content, content_attributes = {})
    deliver(content: content, content_attributes: content_attributes)
  end

  def file(blob, caption = nil)
    deliver(content: caption, attachments: [blob], preview: I18n.t('agent_tools.preview.file', name: blob.filename.to_s))
  end

  def activity(content)
    return previews << I18n.t('agent_tools.preview.activity', text: content) if sending_disabled?

    conversation.messages.create!(account_id: conversation.account_id, inbox_id: conversation.inbox_id, message_type: :activity,
                                  content: content)
  end

  private

  attr_reader :context

  delegate :conversation, to: :context

  def deliver(content:, content_attributes: {}, attachments: nil, preview: nil)
    return previews << (preview || content.to_s) if sending_disabled?

    params = { content: content.presence, private: false, content_attributes: content_attributes, attachments: attachments }
    Messages::MessageBuilder.new(nil, conversation, params.compact).perform
  end

  def sending_disabled?
    context.simulate || conversation.nil?
  end
end
