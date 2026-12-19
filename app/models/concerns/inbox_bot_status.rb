module InboxBotStatus
  extend ActiveSupport::Concern

  # A KzChat AI agent counts as a bot: new conversations start pending (Automação), out of the
  # distribution to people, and a resolved one the customer writes again goes back to it
  def active_bot?
    external_bot_active? || ai_agent_active?
  end

  def ai_agent_active?
    ai_agent_inbox.present? && ai_agent_inbox.ai_agent.active?
  end

  def external_bot_active?
    agent_bot_active? || dialogflow_active?
  end

  def conflicting_bot_provider(provider)
    return 'Agent Bot' if provider != :agent_bot && agent_bot_active?
    return 'Dialogflow' if provider != :dialogflow && dialogflow_active?

    nil
  end

  private

  # Bot links can outlive their bot until async cleanup runs.
  def agent_bot_active?
    AgentBotInbox.active.joins(:agent_bot).exists?(inbox_id: id)
  end

  def dialogflow_active?
    hooks.exists?(account_id: account_id, app_id: %w[dialogflow], status: 'enabled')
  end
end
