# More than one Meta app for the official WhatsApp: the installation's own app (the
# WHATSAPP_APP_* settings) keeps serving every account, and the Super Admin adds other apps
# and says which accounts may use each.
class CreateMetaApps < ActiveRecord::Migration[7.1]
  def change
    create_table :meta_apps do |t|
      t.string :name, null: false
      t.string :app_id, null: false
      t.text :app_secret, null: false
      t.string :configuration_id, null: false
      t.timestamps
    end
    add_index :meta_apps, :app_id, unique: true

    create_table :meta_app_accounts do |t|
      t.references :meta_app, null: false, index: false
      t.references :account, null: false, index: true
      t.timestamps
    end
    add_index :meta_app_accounts, [:meta_app_id, :account_id], unique: true
  end
end
