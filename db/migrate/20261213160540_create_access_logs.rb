class CreateAccessLogs < ActiveRecord::Migration[7.1]
  def change
    # KzNet audit ("Auditoria" › Acessos): every sign-in attempt, successful or not
    create_table :access_logs do |t|
      t.bigint :user_id
      t.string :email, null: false
      t.boolean :success, null: false, default: false
      t.string :login_method, null: false
      t.string :failure_reason
      t.string :remote_ip
      t.string :user_agent
      t.datetime :created_at, null: false
    end
    add_index :access_logs, [:user_id, :created_at]
    add_index :access_logs, [:email, :created_at]
    add_index :access_logs, :created_at
  end
end
