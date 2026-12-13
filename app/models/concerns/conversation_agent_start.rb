# A conversation an agent started ("Iniciar conversa") is never the bot's: the bot's webhook
# (n8n) gets nothing from it. Once it is resolved, a new contact from the customer is a normal
# conversation again, even when the inbox reopens this one.
module ConversationAgentStart
  extend ActiveSupport::Concern

  STARTED_BY_AGENT_KEY = 'started_by_agent'.freeze

  included do
    before_save :forget_agent_start, if: -> { will_save_change_to_status? && resolved? && started_by_agent? }
  end

  def started_by_agent?
    additional_attributes.is_a?(Hash) && additional_attributes[STARTED_BY_AGENT_KEY] == true
  end

  private

  def forget_agent_start
    self.additional_attributes = additional_attributes.except(STARTED_BY_AGENT_KEY)
  end
end
