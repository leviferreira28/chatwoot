# The ready-made template an AI agent was created from and the company data typed for it
# (products offered and their names, cities...), so the agent can be updated when the
# template changes without typing them again
class AddTemplateToAiAgents < ActiveRecord::Migration[7.1]
  def change
    add_column :ai_agents, :template_key, :string
    add_column :ai_agents, :template_values, :jsonb, null: false, default: {}
  end
end
