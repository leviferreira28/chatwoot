class AddModernFeaturesToInternalChatMessages < ActiveRecord::Migration[7.1]
  def change
    # Reply quoting another message, emoji reactions ({ "👍" => [user ids] }), the colleagues
    # @mentioned, and when the sender edited or deleted the message
    change_table :internal_chat_messages, bulk: true do |t|
      t.bigint :reply_to_id
      t.jsonb :reactions, null: false, default: {}
      t.jsonb :mentioned_user_ids, null: false, default: []
      t.datetime :edited_at
      t.datetime :deleted_at
    end
  end
end
