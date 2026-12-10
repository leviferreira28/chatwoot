class CreateConversationAiLogs < ActiveRecord::Migration[7.1]
  def change
    create_table :conversation_ai_logs do |t|
      t.references :account, null: false
      t.references :conversation, null: false, index: false
      t.string :kind, null: false, default: 'step'
      t.string :title, null: false
      t.jsonb :details, null: false, default: {}
      t.datetime :created_at, null: false
    end
    add_index :conversation_ai_logs, [:conversation_id, :created_at]
  end
end
