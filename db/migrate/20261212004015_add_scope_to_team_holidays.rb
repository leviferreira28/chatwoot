class AddScopeToTeamHolidays < ActiveRecord::Migration[7.1]
  def change
    # National, state (with the UF) or municipal (with the UF and the city) holiday;
    # automatic marks the national ones the account fills by itself every year
    change_table :team_holidays, bulk: true do |t|
      t.string :holiday_scope, null: false, default: 'national'
      t.string :state
      t.string :city
      t.boolean :automatic, null: false, default: false
    end
  end
end
