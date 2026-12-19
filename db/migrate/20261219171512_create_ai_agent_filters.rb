class CreateAiAgentFilters < ActiveRecord::Migration[7.1]
  def change
    create_table :ai_agent_filters do |t|
      t.references :account, null: false
      t.string :match_type, null: false
      t.string :pattern, null: false, default: ''
      t.string :scope, null: false, default: 'any'
      t.string :filter_action, null: false
      t.text :reply_text, null: false, default: ''
      t.integer :inbox_ids, array: true, null: false, default: []
      t.string :phones, array: true, null: false, default: []
      t.boolean :active, null: false, default: true
      t.integer :hits, null: false, default: 0
      t.timestamps
    end
  end
end
