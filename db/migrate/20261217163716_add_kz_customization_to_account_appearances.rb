# Aparência (KzNet support): primary color for dark mode, the K-Zé glow color and the home
# page layout (blocks, welcome text and announcement)
class AddKzCustomizationToAccountAppearances < ActiveRecord::Migration[7.1]
  def change
    add_column :account_appearances, :primary_color_dark, :string
    add_column :account_appearances, :mascot_color, :string
    add_column :account_appearances, :home_layout, :jsonb, null: false, default: {}
  end
end
