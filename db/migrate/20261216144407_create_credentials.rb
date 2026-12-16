# API keys in one place: an account's own (Settings › Credenciais) and the installation's
# global ones (Super Admin › Credenciais), shared with the accounts the Super Admin picks.
# Each AI feature of an account names the credential and model it uses.
class CreateCredentials < ActiveRecord::Migration[7.1]
  def change
    create_credentials
    create_credential_accounts
    create_ai_feature_settings
  end

  private

  def create_credentials
    create_table :credentials do |t|
      t.references :account, null: true, index: true
      t.string :name, null: false
      t.string :provider, null: false
      t.text :api_key, null: false
      t.string :base_url
      t.string :default_model
      t.jsonb :settings, null: false, default: {}
      t.timestamps
    end
  end

  def create_credential_accounts
    create_table :credential_accounts do |t|
      t.references :credential, null: false, index: false
      t.references :account, null: false, index: true
      t.timestamps
    end
    add_index :credential_accounts, [:credential_id, :account_id], unique: true
  end

  def create_ai_feature_settings
    create_table :ai_feature_settings do |t|
      t.references :account, null: false, index: false
      t.string :feature, null: false
      t.references :credential, null: false, index: true
      t.string :model
      t.timestamps
    end
    add_index :ai_feature_settings, [:account_id, :feature], unique: true
  end
end
