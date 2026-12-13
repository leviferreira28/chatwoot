class AddAssignmentLimitToTeamMembers < ActiveRecord::Migration[7.1]
  def change
    # The agent's own limit of simultaneous conversations in the team; when set, it replaces
    # the inbox's limit for them (as Opa! Suite's per-agent department limit)
    add_column :team_members, :assignment_limit, :integer
  end
end
