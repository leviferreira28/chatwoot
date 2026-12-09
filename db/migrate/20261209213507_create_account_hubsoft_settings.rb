class CreateAccountHubsoftSettings < ActiveRecord::Migration[7.1]
  def change
    create_table :account_hubsoft_settings do |t|
      t.references :account, null: false, index: { unique: true }
      t.boolean :enabled, null: false, default: true
      t.string :base_url, null: false
      t.string :client_id, null: false
      t.text :client_secret, null: false
      t.string :username, null: false
      t.text :password, null: false
      t.timestamps
    end
  end
end
