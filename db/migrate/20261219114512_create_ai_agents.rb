class CreateAiAgents < ActiveRecord::Migration[7.1]
  def change
    create_agents
    create_agent_inboxes
  end

  private

  def create_agents
    create_table :ai_agents do |t|
      t.references :account, null: false, index: false
      t.references :credential
      t.references :default_reason
      t.string :name, null: false
      t.string :role, null: false
      t.text :handoff_description, null: false, default: ''
      t.text :prompt, null: false, default: ''
      t.text :internal_base, null: false, default: ''
      t.string :tools, array: true, null: false, default: []
      t.string :model
      t.string :fallback_model
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :ai_agents, [:account_id, :name], unique: true
  end

  def create_agent_inboxes
    create_table :ai_agent_inboxes do |t|
      t.references :account, null: false
      t.references :inbox, null: false, index: { unique: true }
      t.references :ai_agent, null: false
      t.timestamps
    end
  end
end
