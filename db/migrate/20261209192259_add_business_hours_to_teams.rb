class AddBusinessHoursToTeams < ActiveRecord::Migration[7.1]
  def change
    change_table :teams, bulk: true do |t|
      t.boolean :business_hours_enabled, null: false, default: false
      t.jsonb :business_hours, null: false, default: []
      t.string :business_hours_timezone, null: false, default: 'America/Bahia'
      t.text :out_of_office_message
    end
  end
end
