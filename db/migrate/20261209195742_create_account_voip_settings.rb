class CreateAccountVoipSettings < ActiveRecord::Migration[7.1]
  def change
    create_table :account_voip_settings do |t|
      t.references :account, null: false, index: { unique: true }
      t.string :provider_name
      t.string :websocket_url, null: false
      t.string :sip_domain, null: false
      t.string :dial_strip_prefix, null: false, default: ''
      t.string :webhook_token, null: false
      t.timestamps
    end

    add_index :account_voip_settings, :webhook_token, unique: true
  end
end
