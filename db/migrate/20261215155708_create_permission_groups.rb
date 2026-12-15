# "Grupos de permissão": what agents in a group may do beyond answering (see the audit,
# return conversations, keep customers, follow their teams on the monitor). Team
# supervisors become the "Supervisor" group of their account.
class CreatePermissionGroups < ActiveRecord::Migration[7.1]
  def up
    create_table :permission_groups do |t|
      t.references :account, null: false, index: false
      t.string :name, null: false
      t.jsonb :permissions, null: false, default: []
      t.timestamps
    end
    add_index :permission_groups, [:account_id, :name], unique: true
    add_reference :account_users, :permission_group, index: true

    AccountUser.reset_column_information
    PermissionGroup.reset_column_information
    supervisors_into_groups
  end

  def down
    remove_reference :account_users, :permission_group
    drop_table :permission_groups
  end

  private

  def supervisors_into_groups
    supervisor_ids = TeamMember.where(supervisor: true).joins(:team).pluck('teams.account_id', :user_id)
    supervisor_ids.group_by(&:first).each do |account_id, pairs|
      account = Account.find(account_id)
      group = PermissionGroup.create!(account: account, name: 'Supervisor', permissions: supervisor_permissions(account))
      AccountUser.agent.where(account_id: account_id, user_id: pairs.map(&:last)).find_each do |account_user|
        account_user.update!(permission_group: group)
      end
    end
  end

  def supervisor_permissions(account)
    permissions = %w[monitor_team return_to_queue]
    permissions << 'mark_loyalty' if account.agents_mark_loyalty == true
    permissions
  end
end
