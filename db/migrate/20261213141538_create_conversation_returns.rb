class CreateConversationReturns < ActiveRecord::Migration[7.1]
  def change
    # Every time a conversation goes back to the queue from an agent: returned with a reason
    # (by the agent or a supervisor, returned_by), or because the agent didn't start it in time
    create_table :conversation_returns do |t|
      t.bigint :account_id, null: false
      t.bigint :conversation_id, null: false
      t.bigint :user_id, null: false
      t.bigint :returned_by_id
      t.bigint :inbox_id, null: false
      t.bigint :team_id
      t.string :kind, null: false
      t.string :reason
      t.timestamps
    end
    add_index :conversation_returns, [:account_id, :created_at]
    add_index :conversation_returns, [:conversation_id, :created_at]
  end
end
