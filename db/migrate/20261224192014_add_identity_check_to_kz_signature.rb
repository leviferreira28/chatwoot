# KzSign identity check by AI: the credential and model the account picked in Integração ›
# KzSign, and on each contract the last result (kept for the team, not in the signed PDF)
class AddIdentityCheckToKzSignature < ActiveRecord::Migration[7.1]
  def change
    add_column :kz_signature_settings, :ai_credential_id, :bigint
    add_column :kz_signature_settings, :ai_model, :string
    add_column :kz_signature_requests, :identity_check, :jsonb, default: {}, null: false
  end
end
