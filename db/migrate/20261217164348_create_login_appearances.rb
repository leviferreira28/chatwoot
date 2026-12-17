# The installation's sign-in page and app icon, set in the Super Admin panel (KzNet)
class CreateLoginAppearances < ActiveRecord::Migration[7.1]
  def change
    create_table :login_appearances do |t|
      t.string :style, null: false, default: 'split'
      t.string :title_start
      t.string :title_brand
      t.string :title_end
      t.string :subtitle
      t.string :mascot_color
      t.boolean :show_mascot, null: false, default: true
      t.timestamps
    end
  end
end
