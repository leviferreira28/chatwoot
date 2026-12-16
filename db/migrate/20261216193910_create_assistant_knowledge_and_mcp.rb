# The agent's assistant: its own prompt and switched-off tools (on the AI feature setting),
# the account's knowledge base (articles typed, files, pages and standard messages, split
# into chunks for the search) and the MCP servers whose tools it may use.
class CreateAssistantKnowledgeAndMcp < ActiveRecord::Migration[7.1]
  def change
    add_column :ai_feature_settings, :instructions, :text
    add_column :ai_feature_settings, :settings, :jsonb, null: false, default: {}
    create_knowledge_articles
    create_knowledge_chunks
    create_mcp_servers
  end

  private

  def create_knowledge_articles
    create_table :knowledge_articles do |t|
      t.references :account, null: false, index: true
      t.string :title, null: false
      t.text :content, null: false, default: ''
      t.string :source, null: false, default: 'text'
      t.string :source_url
      t.string :file_name
      t.timestamps
    end
  end

  def create_knowledge_chunks
    create_table :knowledge_chunks do |t|
      t.references :account, null: false, index: true
      t.references :knowledge_article, null: false, index: true
      t.integer :position, null: false, default: 0
      t.text :content, null: false
      t.timestamps
    end
    add_index :knowledge_chunks, "to_tsvector('portuguese', content)", using: :gin, name: 'index_knowledge_chunks_on_content_search'
  end

  def create_mcp_servers
    create_table :mcp_servers do |t|
      t.references :account, null: false, index: true
      t.references :credential, null: true, index: true
      t.string :name, null: false
      t.string :url, null: false
      t.string :auth_header, null: false, default: 'Authorization'
      t.boolean :enabled, null: false, default: true
      t.jsonb :tools, null: false, default: []
      t.jsonb :enabled_tools, null: false, default: []
      t.string :last_error
      t.datetime :synced_at
      t.timestamps
    end
  end
end
