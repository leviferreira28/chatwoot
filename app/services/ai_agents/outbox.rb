# Messages the AI writes at once, outside the paced reply (AiAgents::Delivery): a filter's
# fixed reply to the customer and private notes for the team. Every message carries the
# agent's name (content_attributes "ai_agent"), so the screen shows who wrote it and the
# reports can tell the AI from people.
class AiAgents::Outbox
  pattr_initialize [:conversation!, :agent!]

  def post(text)
    create(text, private: false)
  end

  def note(text)
    create(text, private: true)
  end

  private

  def create(content, private:)
    conversation.messages.create!(account: conversation.account, inbox: conversation.inbox, message_type: :outgoing,
                                  private: private, content: content,
                                  content_attributes: { 'ai_agent' => { 'id' => agent.id, 'name' => agent.name,
                                                                        'avatar_url' => agent.avatar_url.presence }.compact })
  end
end
