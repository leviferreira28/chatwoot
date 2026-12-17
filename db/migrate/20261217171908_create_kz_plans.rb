# KzNet plans for the tenants (accounts): price, trial, limits of agents and channels by type,
# the features they include and how they show on the public pricing page
class CreateKzPlans < ActiveRecord::Migration[7.1]
  def change
    create_table :kz_plans do |t|
      t.string :name, null: false
      t.string :description
      t.integer :price_cents, null: false, default: 0
      t.integer :trial_days, null: false, default: 0
      t.integer :agents_limit
      t.jsonb :inbox_limits, null: false, default: {}
      t.jsonb :features, null: false, default: []
      t.boolean :visible, null: false, default: false
      t.boolean :highlighted, null: false, default: false
      t.integer :position, null: false, default: 0
      t.timestamps
    end

    add_reference :accounts, :kz_plan, null: true
    add_column :accounts, :trial_ends_at, :datetime
  end
end
