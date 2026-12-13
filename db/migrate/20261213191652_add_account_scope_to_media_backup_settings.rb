class AddAccountScopeToMediaBackupSettings < ActiveRecord::Migration[7.1]
  # The backup copies the files of every account, or only of the chosen ones
  def change
    change_table :media_backup_settings, bulk: true do |t|
      t.boolean :all_accounts, null: false, default: true
      t.bigint :account_ids, array: true, null: false, default: []
    end
  end
end
