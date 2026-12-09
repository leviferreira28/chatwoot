class CreateCallLogs < ActiveRecord::Migration[7.1]
  def change
    create_table :call_logs do |t|
      t.references :account, null: false, index: false
      t.references :user, null: false, index: false
      t.references :contact, index: false
      t.references :conversation, index: false
      t.string :phone, null: false
      t.integer :direction, null: false
      t.integer :status, null: false
      t.integer :duration_seconds, null: false, default: 0
      t.datetime :started_at, null: false
      t.string :recording_url
      t.timestamps
    end

    add_index :call_logs, [:account_id, :started_at]
    add_index :call_logs, [:account_id, :user_id, :started_at]
  end
end
