class CreateAccountAppearances < ActiveRecord::Migration[7.1]
  def change
    create_table :account_appearances do |t|
      t.references :account, null: false, index: { unique: true }
      t.string :app_name
      t.string :primary_color
      t.string :sidebar_background
      t.string :sidebar_text
      t.timestamps
    end
  end
end
