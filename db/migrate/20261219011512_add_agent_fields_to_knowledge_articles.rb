class AddAgentFieldsToKnowledgeArticles < ActiveRecord::Migration[7.1]
  def change
    change_table :knowledge_articles, bulk: true do |t|
      t.string :agent_mode, null: false, default: 'search'
      t.string :agents, array: true, null: false, default: []
      t.string :category
      t.string :group_name
      t.text :keywords, null: false, default: ''
      t.integer :priority, null: false, default: 40
      t.string :content_format, null: false, default: 'text'
      t.boolean :active, null: false, default: true
    end
  end
end
