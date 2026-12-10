class AddTeamIdsToAgentPauses < ActiveRecord::Migration[7.1]
  def change
    # Empty means the agent paused for every team
    add_column :agent_pauses, :team_ids, :bigint, array: true, default: [], null: false
  end
end
