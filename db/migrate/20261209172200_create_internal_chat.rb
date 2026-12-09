class CreateInternalChat < ActiveRecord::Migration[8.0]
  def change
    create_table :internal_chat_rooms do |t|
      t.references :account, null: false, index: true
      t.integer :room_type, null: false, default: 0
      t.string :name
      t.references :created_by, index: false
      t.datetime :last_message_at
      t.timestamps
    end

    create_table :internal_chat_members do |t|
      t.references :room, null: false, index: false
      t.references :user, null: false, index: true
      t.datetime :last_read_at
      t.timestamps

      t.index [:room_id, :user_id], unique: true
    end

    create_table :internal_chat_messages do |t|
      t.references :room, null: false, index: false
      t.references :account, null: false, index: false
      t.references :sender, index: false
      t.text :content
      t.bigint :shared_conversation_id
      t.timestamps

      t.index [:room_id, :id]
    end
  end
end
