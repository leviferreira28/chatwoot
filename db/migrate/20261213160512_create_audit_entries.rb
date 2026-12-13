class CreateAuditEntries < ActiveRecord::Migration[7.1]
  def change
    # KzNet audit ("Auditoria" › Alterações): who created, changed or deleted what, from which IP,
    # with each field's value before and after (details), plus sensitive conversation actions
    create_table :audit_entries do |t|
      t.bigint :account_id, null: false
      t.bigint :user_id
      t.string :user_name
      t.string :remote_ip
      t.string :action, null: false
      t.string :screen, null: false
      t.string :record_type, null: false
      t.bigint :record_id
      t.string :record_label
      t.jsonb :details, null: false, default: {}
      t.datetime :created_at, null: false
    end
    add_index :audit_entries, [:account_id, :created_at]
    add_index :audit_entries, [:record_type, :record_id, :created_at]
  end
end
