class CreatePauseReasonsAndAgentPauses < ActiveRecord::Migration[8.0]
  def change
    create_table :pause_reasons do |t|
      t.references :account, null: false, index: true
      t.string :name, null: false
      t.integer :max_duration_minutes
      t.boolean :active, null: false, default: true
      t.timestamps
    end

    create_table :agent_pauses do |t|
      t.references :account, null: false, index: false
      t.references :user, null: false, index: false
      t.references :pause_reason, null: false, index: true
      t.references :ended_by, index: false
      t.string :reason_name, null: false
      t.integer :max_duration_minutes
      t.datetime :started_at, null: false
      t.datetime :ended_at
      t.timestamps

      t.index [:account_id, :started_at]
      t.index [:account_id, :user_id, :ended_at]
    end
  end
end
