class CreateKzSignatures < ActiveRecord::Migration[7.1]
  def change
    create_table :kz_signature_settings do |t|
      t.references :account, null: false, index: { unique: true }
      t.text :certificate
      t.text :certificate_password
      t.string :certificate_subject
      t.string :certificate_issuer
      t.datetime :certificate_expires_at
      t.string :tsa_url
      t.integer :link_days, null: false, default: 7
      t.timestamps
    end

    create_table :kz_signature_templates do |t|
      t.references :account, null: false, index: true
      t.string :name, null: false
      t.jsonb :variables, null: false, default: []
      t.jsonb :fixed_values, null: false, default: {}
      t.jsonb :options, null: false, default: {}
      t.boolean :active, null: false, default: true
      t.timestamps
    end

    create_table :kz_signature_requests do |t|
      t.references :account, null: false, index: false
      t.references :conversation, null: false, index: true
      t.references :contact, null: true, index: true
      t.references :kz_signature_template, null: true, index: true
      t.string :token, null: false
      t.string :name, null: false
      t.string :status, null: false, default: 'pending'
      t.string :signer_name, null: false
      t.string :signer_phone
      t.string :sent_by
      t.jsonb :answers, null: false, default: []
      t.jsonb :options, null: false, default: {}
      t.jsonb :events, null: false, default: []
      t.string :otp_digest
      t.datetime :otp_sent_at
      t.integer :otp_sends, null: false, default: 0
      t.integer :otp_attempts, null: false, default: 0
      t.datetime :otp_verified_at
      t.string :original_sha256
      t.string :signed_sha256
      t.datetime :expires_at, null: false
      t.datetime :signed_at
      t.timestamps
    end
    add_index :kz_signature_requests, :token, unique: true
    add_index :kz_signature_requests, [:account_id, :status]
  end
end
