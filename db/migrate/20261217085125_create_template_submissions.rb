# Message templates created in KzChat and sent to Meta for approval: who created them, what
# was sent (to correct a rejected one) and the status Meta gave, to tell the creator
class CreateTemplateSubmissions < ActiveRecord::Migration[7.1]
  def change
    create_table :template_submissions do |t|
      t.references :account, null: false, index: true
      t.references :inbox, null: false, index: true
      t.references :user, index: true
      t.string :name, null: false
      t.string :language, null: false
      t.string :category, null: false
      t.string :status, null: false, default: 'PENDING'
      t.text :rejected_reason
      t.string :meta_template_id
      t.jsonb :payload, null: false, default: {}
      t.datetime :status_checked_at
      t.timestamps
    end
    add_index :template_submissions, [:inbox_id, :name, :language]
    add_index :template_submissions, :status
  end
end
