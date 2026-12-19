class CreateServiceReasons < ActiveRecord::Migration[7.1]
  def change
    create_table :service_reasons do |t|
      t.references :account, null: false, index: false
      t.references :team, index: false
      t.string :name, null: false
      t.text :description, null: false, default: ''
      t.text :instructions, null: false, default: ''
      t.string :label_title
      t.integer :hubsoft_ticket_type_id
      t.integer :hubsoft_order_type_id
      t.boolean :disables_order, null: false, default: false
      t.boolean :auto_close, null: false, default: false
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :service_reasons, [:account_id, :name], unique: true
  end
end
