class CreateAgentToolsTables < ActiveRecord::Migration[7.1]
  def change
    create_table :agent_tool_settings do |t|
      t.references :account, null: false, index: { unique: true }
      t.string :disabled_tools, array: true, null: false, default: []
      t.jsonb :config, null: false, default: {}
      t.timestamps
    end

    create_table :agent_conversation_states do |t|
      t.references :account, null: false
      t.references :conversation, index: { unique: true, where: 'conversation_id IS NOT NULL' }
      t.references :user, index: false
      t.jsonb :data, null: false, default: {}
      t.timestamps
    end
    add_index :agent_conversation_states, [:account_id, :user_id], unique: true, where: 'conversation_id IS NULL',
                                                                    name: 'index_agent_conversation_states_on_test_session'

    create_table :agent_tool_runs do |t|
      t.references :account, null: false, index: false
      t.references :conversation, index: false
      t.references :user, index: false
      t.string :tool, null: false
      t.string :agent
      t.string :status, null: false
      t.boolean :simulated, null: false, default: false
      t.jsonb :input, null: false, default: {}
      t.text :message
      t.integer :duration_ms
      t.datetime :created_at, null: false
    end
    add_index :agent_tool_runs, [:account_id, :created_at]
    add_index :agent_tool_runs, [:conversation_id, :tool]
  end
end
