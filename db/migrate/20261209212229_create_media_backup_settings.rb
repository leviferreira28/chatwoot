class CreateMediaBackupSettings < ActiveRecord::Migration[7.1]
  def change
    create_table :media_backup_settings do |t|
      t.boolean :enabled, null: false, default: true
      t.string :endpoint
      t.string :region, null: false
      t.string :bucket, null: false
      t.string :prefix
      t.boolean :force_path_style, null: false, default: false
      t.string :access_key_id, null: false
      t.text :secret_access_key, null: false
      t.bigint :last_blob_id, null: false, default: 0
      t.integer :backed_up_count, null: false, default: 0
      t.datetime :last_run_at
      t.text :last_error
      t.timestamps
    end
  end
end
