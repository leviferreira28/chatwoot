# "Ver relatórios": the reports a permission group may see
class AddReportKeysToPermissionGroups < ActiveRecord::Migration[7.1]
  def change
    add_column :permission_groups, :report_keys, :jsonb, null: false, default: []
  end
end
