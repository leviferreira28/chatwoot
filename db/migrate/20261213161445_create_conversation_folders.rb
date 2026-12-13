class CreateConversationFolders < ActiveRecord::Migration[7.1]
  # KzNet "Minhas pastas": an agent groups conversations to act on all of them at once, and
  # may share the folder with agents or teams
  def change
    create_folders
    create_shares
    create_items
  end

  private

  def create_folders
    create_table :conversation_folders do |t|
      t.bigint :account_id, null: false
      t.bigint :user_id, null: false
      t.string :name, null: false
      t.string :color, null: false, default: 'blue'
      t.timestamps
    end
    add_index :conversation_folders, [:account_id, :user_id]
  end

  def create_shares
    create_table :conversation_folder_shares do |t|
      t.bigint :conversation_folder_id, null: false
      t.bigint :user_id
      t.bigint :team_id
      t.datetime :created_at, null: false
    end
    add_index :conversation_folder_shares, [:conversation_folder_id, :user_id],
              unique: true, where: 'user_id IS NOT NULL', name: 'index_folder_shares_on_folder_and_user'
    add_index :conversation_folder_shares, [:conversation_folder_id, :team_id],
              unique: true, where: 'team_id IS NOT NULL', name: 'index_folder_shares_on_folder_and_team'
    add_index :conversation_folder_shares, :user_id
    add_index :conversation_folder_shares, :team_id
  end

  def create_items
    create_table :conversation_folder_items do |t|
      t.bigint :conversation_folder_id, null: false
      t.bigint :conversation_id, null: false
      t.datetime :created_at, null: false
    end
    add_index :conversation_folder_items, [:conversation_folder_id, :conversation_id],
              unique: true, name: 'index_folder_items_on_folder_and_conversation'
    add_index :conversation_folder_items, :conversation_id
  end
end
