# KzSign: a verification code also by e-mail (its own state, beside the WhatsApp one), the
# signer's e-mail, who sent each contract (only they and administrators may cancel it) and the
# key of the QR Code that lets the ITI validator fetch the signed PDF.
class AddKzSignatureSteps < ActiveRecord::Migration[7.1]
  def change
    change_table :kz_signature_requests, bulk: true do |t|
      t.string :signer_email
      t.string :email_otp_digest
      t.datetime :email_otp_sent_at
      t.integer :email_otp_sends, default: 0, null: false
      t.integer :email_otp_attempts, default: 0, null: false
      t.datetime :email_otp_verified_at
      t.bigint :sent_by_user_id
      t.string :verify_token
      t.index :verify_token, unique: true
    end
    add_column :zapsign_documents, :sent_by_user_id, :bigint
  end
end
