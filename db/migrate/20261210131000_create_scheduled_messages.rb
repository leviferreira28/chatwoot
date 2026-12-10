class CreateScheduledMessages < ActiveRecord::Migration[7.1]
  def change
    create_table :scheduled_messages do |t|
      t.references :account, null: false
      t.references :conversation, null: false
      t.references :user, null: false
      t.text :content, null: false
      t.datetime :send_at, null: false
      t.integer :status, null: false, default: 0
      t.bigint :message_id
      t.string :error
      t.timestamps
    end
    add_index :scheduled_messages, [:status, :send_at]
  end
end
