# The version of the template an AI agent last took its texts from, and those texts as the
# template made them (prompt, base, handoff, tools), so an update can tell the template's
# changes from the company's own edits, section by section
class AddTemplateSnapshotToAiAgents < ActiveRecord::Migration[7.1]
  def change
    add_column :ai_agents, :template_version, :string
    add_column :ai_agents, :template_snapshot, :jsonb, null: false, default: {}
  end
end
