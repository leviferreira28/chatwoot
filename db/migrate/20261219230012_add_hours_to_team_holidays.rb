# A holiday may have its own hours: follow each team's holiday hours (team), close every
# team it covers (closed) or open them in a special period (custom, open_time to close_time)
class AddHoursToTeamHolidays < ActiveRecord::Migration[7.1]
  def change
    change_table :team_holidays, bulk: true do |t|
      t.string :hours_mode, null: false, default: 'team'
      t.string :open_time
      t.string :close_time
    end
  end
end
