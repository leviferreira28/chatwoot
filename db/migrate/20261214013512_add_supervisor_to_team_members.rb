class AddSupervisorToTeamMembers < ActiveRecord::Migration[7.1]
  def change
    add_column :team_members, :supervisor, :boolean, default: false, null: false
  end
end
