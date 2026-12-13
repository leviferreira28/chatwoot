class AddDistributionSettingsToTeamMembers < ActiveRecord::Migration[7.1]
  def change
    # Whether the agent takes part in the team's automatic distribution, and their weight in
    # the "por peso" distribution mode (a weight of 2 gets twice the conversations of 1)
    change_table :team_members, bulk: true do |t|
      t.boolean :receives_auto_assignment, null: false, default: true
      t.integer :distribution_weight, null: false, default: 1
    end
  end
end
