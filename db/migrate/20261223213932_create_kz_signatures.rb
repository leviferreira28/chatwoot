class CreateKzSignatures < ActiveRecord::Migration[7.1]
  def change
    create_settings
    create_templates
    create_requests
  end

  private

  def create_settings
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
  end

  def create_templates
    create_table :kz_signature_templates do |t|
      t.references :account, null: false, index: true
      t.string :name, null: false
      t.jsonb :variables, null: false, default: []
      t.jsonb :fixed_values, null: false, default: {}
      t.jsonb :options, null: false, default: {}
      t.boolean :active, null: false, default: true
      t.timestamps
    end
  end

  def create_requests
    create_table :kz_signature_requests do |t|
      request_columns(t)
      verification_columns(t)
      t.timestamps
    end
    add_index :kz_signature_requests, :token, unique: true
    add_index :kz_signature_requests, [:account_id, :status]
  end

  def request_columns(table)
    table.references :account, null: false, index: false
    table.references :conversation, null: false, index: true
    table.references :contact, null: true, index: true
    table.references :kz_signature_template, null: true, index: true
    table.string :token, null: false
    table.string :name, null: false
    table.string :status, null: false, default: 'pending'
    table.string :signer_name, null: false
    table.string :signer_phone
    table.string :sent_by
    table.jsonb :answers, null: false, default: []
    table.jsonb :options, null: false, default: {}
    table.jsonb :events, null: false, default: []
  end

  # The WhatsApp code, the hashes of the PDF and when the link ends and the contract was signed
  def verification_columns(table)
    table.string :otp_digest
    table.datetime :otp_sent_at
    table.integer :otp_sends, null: false, default: 0
    table.integer :otp_attempts, null: false, default: 0
    table.datetime :otp_verified_at
    table.string :original_sha256
    table.string :signed_sha256
    table.datetime :expires_at, null: false
    table.datetime :signed_at
  end
end
