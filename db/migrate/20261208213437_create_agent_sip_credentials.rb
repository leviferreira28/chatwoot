class CreateAgentSipCredentials < ActiveRecord::Migration[8.0]
  def change
    create_table :agent_sip_credentials do |t|
      t.references :account, null: false, index: false
      t.references :user, null: false, index: true
      t.string :sip_username, null: false
      t.text :sip_password, null: false
      t.timestamps

      t.index [:account_id, :user_id], unique: true
    end
  end
end
