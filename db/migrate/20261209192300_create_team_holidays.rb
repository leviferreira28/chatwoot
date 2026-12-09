class CreateTeamHolidays < ActiveRecord::Migration[7.1]
  def change
    create_table :team_holidays do |t|
      t.references :account, null: false, index: false
      t.references :team, index: false
      t.string :name, null: false
      t.boolean :all_day, null: false, default: true
      t.date :date
      t.datetime :starts_at
      t.datetime :ends_at
      t.timestamps
    end

    add_index :team_holidays, [:account_id, :date]
    add_index :team_holidays, [:account_id, :ends_at]
  end
end
