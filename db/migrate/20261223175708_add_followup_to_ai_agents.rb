class AddFollowupToAiAgents < ActiveRecord::Migration[7.1]
  def change
    add_column :ai_agents, :followup, :jsonb, default: {}, null: false
  end
end
