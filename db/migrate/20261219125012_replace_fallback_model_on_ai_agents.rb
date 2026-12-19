class ReplaceFallbackModelOnAiAgents < ActiveRecord::Migration[7.1]
  def change
    add_column :ai_agents, :fallbacks, :jsonb, null: false, default: []
    remove_column :ai_agents, :fallback_model, :string
  end
end
