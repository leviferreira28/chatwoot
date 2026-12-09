class CreateSmtpSettings < ActiveRecord::Migration[7.1]
  def change
    create_table :smtp_settings do |t|
      t.boolean :enabled, null: false, default: true
      t.string :address, null: false
      t.integer :port, null: false
      t.string :security, null: false, default: 'starttls'
      t.string :username
      t.text :password
      t.string :domain
      t.string :sender_name
      t.string :sender_email, null: false
      t.timestamps
    end
  end
end
