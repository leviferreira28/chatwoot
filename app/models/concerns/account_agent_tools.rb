# The AI agents' tools of an account: their settings, the conversation states they keep and
# the log of their calls, the reasons of service the agents pick, the agents themselves and
# the channels they answer
module AccountAgentTools
  extend ActiveSupport::Concern

  included do
    has_one :agent_tool_setting, dependent: :destroy_async
    has_many :agent_conversation_states, dependent: :destroy_async
    has_many :agent_tool_runs, dependent: :destroy_async
    has_many :service_reasons, dependent: :destroy_async
    has_many :ai_agents, dependent: :destroy_async
    has_many :ai_agent_inboxes, dependent: :destroy_async
    has_many :ai_agent_filters, dependent: :destroy_async
  end
end
