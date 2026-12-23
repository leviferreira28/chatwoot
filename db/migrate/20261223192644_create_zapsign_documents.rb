class CreateZapsignDocuments < ActiveRecord::Migration[7.1]
  def change
    create_table :zapsign_documents do |t|
      t.references :account, null: false, index: false
      t.references :conversation, null: false, index: true
      t.references :contact, null: true, index: true
      t.string :doc_token, null: false
      t.string :template_token, null: false
      t.string :name, null: false
      t.string :status, null: false, default: 'pending'
      t.string :sign_url
      t.string :sent_by
      t.jsonb :answers, null: false, default: []
      t.datetime :signed_at
      t.timestamps
    end
    add_index :zapsign_documents, [:account_id, :doc_token], unique: true
  end
end
