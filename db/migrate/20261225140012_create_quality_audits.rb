# Monthly quality audit of the attendances by AI (Relatórios › Auditoria): the account's
# settings, one run per month and kind, and one audited conversation per item
class CreateQualityAudits < ActiveRecord::Migration[7.1]
  def change
    create_settings
    create_runs
    create_items
  end

  private

  def create_settings
    create_table :quality_audit_settings do |t|
      t.references :account, null: false, index: { unique: true }
      t.boolean :enabled, null: false, default: false
      t.bigint :credential_id
      t.string :ai_model
      t.integer :sample_size, null: false, default: 30
      t.integer :min_replies, null: false, default: 4
      t.bigint :excluded_user_ids, array: true, null: false, default: []
      t.string :recipients
      t.text :company_rules
      t.timestamps
    end
  end

  def create_runs
    create_table :quality_audit_runs do |t|
      t.references :account, null: false, index: false
      t.string :kind, null: false, default: 'agents'
      t.date :period_start, null: false
      t.date :period_end, null: false
      t.string :status, null: false, default: 'running'
      t.integer :items_count, null: false, default: 0
      t.datetime :finished_at
      t.datetime :report_sent_at
      t.string :error
      t.timestamps
      # The default name passes PostgreSQL's 63-character limit
      t.index [:account_id, :kind, :period_start], unique: true, name: 'index_quality_audit_runs_on_account_kind_period'
    end
  end

  def create_items
    create_table :quality_audit_items do |t|
      t.references :quality_audit_run, null: false, index: false
      t.bigint :account_id, null: false
      t.bigint :conversation_id, null: false
      t.bigint :user_id
      t.bigint :team_id
      t.string :status, null: false, default: 'pending'
      t.decimal :score, precision: 4, scale: 1
      t.string :classification
      t.boolean :critical, null: false, default: false
      t.boolean :audio_limited, null: false, default: false
      t.integer :total_in_period
      t.jsonb :result, null: false, default: {}
      t.string :error
      t.timestamps
      t.index [:quality_audit_run_id, :status]
      t.index [:quality_audit_run_id, :user_id]
    end
  end
end
