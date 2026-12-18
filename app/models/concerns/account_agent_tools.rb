# The AI agents' tools of an account: their settings, the conversation states they keep and
# the log of their calls
module AccountAgentTools
  extend ActiveSupport::Concern

  included do
    has_one :agent_tool_setting, dependent: :destroy_async
    has_many :agent_conversation_states, dependent: :destroy_async
    has_many :agent_tool_runs, dependent: :destroy_async
  end
end
