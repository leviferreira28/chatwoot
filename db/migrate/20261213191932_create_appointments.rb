class CreateAppointments < ActiveRecord::Migration[7.1]
  # KzNet "Agendamentos": a return or future service an agent schedules for a contact, with a
  # warning to the agent at the time
  def change
    create_table :appointments do |t|
      t.bigint :account_id, null: false
      t.bigint :user_id, null: false
      t.bigint :created_by_id
      t.bigint :contact_id, null: false
      t.bigint :conversation_id
      t.datetime :due_at, null: false
      t.text :description, null: false
      t.integer :status, null: false, default: 0
      t.datetime :notified_at
      t.datetime :done_at
      t.timestamps
    end
    add_index :appointments, [:account_id, :user_id, :status, :due_at], name: 'idx_on_account_id_user_id_status_due_at_appointments'
    add_index :appointments, [:status, :due_at]
    add_index :appointments, :conversation_id
    add_index :appointments, :contact_id
  end
end
