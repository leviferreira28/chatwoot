# Messages a tool sends to the customer, and the activity line the team sees, in the
# conversation of the call. In a simulation nothing is sent: the texts are collected so
# the Tools screen can show what would have gone.
class AgentTools::Sender
  attr_reader :previews

  def initialize(context)
    @context = context
    @previews = []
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
