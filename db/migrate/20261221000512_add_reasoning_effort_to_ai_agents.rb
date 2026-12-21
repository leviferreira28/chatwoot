# How much an OpenAI reasoning model thinks before answering (none, low, medium, high);
# low is what the n8n agents used
class AddReasoningEffortToAiAgents < ActiveRecord::Migration[7.1]
  def change
    add_column :ai_agents, :reasoning_effort, :string, null: false, default: 'low'
  end
end
