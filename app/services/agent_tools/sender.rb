# Messages a tool sends to the customer, and the activity line the team sees, in the
# conversation of the call. In a simulation nothing is sent: the texts are collected so
# the Tools screen can show what would have gone. Paced messages go one after the other
# (AgentTools::PacedSendJob): each waits for the previous one to be sent, plus the pause
# between balloons, and the AI's own reply waits until the last one was sent (BUSY_KEY, read
# by AiAgents::DeliveryJob).
class AgentTools::Sender
  # The first paced message waits for the PDF (Chatwoot sends attachments 2 s later, then uploads)
  FIRST_PACE = 5
  QUEUE_KEY = 'ai_agents:paced:%<id>d'.freeze
  BUSY_KEY = 'ai_agents:tools_sending:%<id>d'.freeze
  # A chain that stopped (job lost) frees the AI's reply after this
  BUSY_TTL = 120

  def self.busy?(conversation)
    Redis::Alfred.exists?(format(BUSY_KEY, id: conversation.id))
  end

  # Starts the chain unless one is already running (that one takes the new message too)
  def self.start_chain(conversation_id, wait)
    return unless Redis::Alfred.set(format(BUSY_KEY, id: conversation_id), 1, nx: true, ex: BUSY_TTL)

    AgentTools::PacedSendJob.set(wait: wait.seconds).perform_later(conversation_id)
  end

  attr_reader :previews

  def initialize(context)
    @context = context
    @previews = []
  end

  # kind "qrcode" ({ 'pix', 'caption' }) or "text" ({ 'content', 'content_attributes' })
  def paced(kind, payload, preview)
    return previews << preview if sending_disabled?

    queue = format(QUEUE_KEY, id: conversation.id)
    Redis::Alfred.lpush(queue, { 'kind' => kind, 'payload' => payload }.to_json)
    Redis::Alfred.expire(queue, BUSY_TTL)
    self.class.start_chain(conversation.id, FIRST_PACE)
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
