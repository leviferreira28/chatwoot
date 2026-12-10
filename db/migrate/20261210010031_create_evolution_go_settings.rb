class CreateEvolutionGoSettings < ActiveRecord::Migration[7.1]
  def change
    create_table :evolution_go_settings do |t|
      t.string :base_url, null: false
      t.text :api_key, null: false
      t.timestamps
    end
  end
end
