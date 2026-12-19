require 'rails_helper'

RSpec.describe TeamBusinessHours do
  let(:account) { create(:account) }
  let(:weekdays) do
    (1..5).map { |day| { 'day_of_week' => day, 'closed' => false, 'open' => '08:00', 'close' => '18:00' } } +
      [{ 'day_of_week' => 0, 'closed' => true, 'open' => '00:00', 'close' => '00:00' }]
  end
  let(:team) do
    create(:team, account: account, business_hours_enabled: true, business_hours: weekdays, business_hours_timezone: 'America/Bahia')
  end
  # Wednesday 2026-12-09 in Bahia (UTC-3)
  let(:wednesday_noon) { Time.find_zone('America/Bahia').parse('2026-12-09 12:00') }

  describe '#open_at?' do
    it 'follows the weekly hours in the team time zone' do
      expect(team.open_at?(wednesday_noon)).to be(true)
      expect(team.open_at?(wednesday_noon.change(hour: 7, min: 59))).to be(false)
      expect(team.open_at?(wednesday_noon.change(hour: 18, min: 0))).to be(true)
      expect(team.open_at?(wednesday_noon.change(hour: 18, min: 1))).to be(false)
    end

    it 'is closed on days marked closed or missing' do
      expect(team.open_at?(wednesday_noon + 4.days)).to be(false) # Sunday
      expect(team.open_at?(wednesday_noon + 3.days)).to be(false) # Saturday, not configured
    end

    it 'is always open when business hours are disabled' do
      team.update!(business_hours_enabled: false)

      expect(team.open_at?(wednesday_noon + 4.days)).to be(true)
    end

    it 'is closed on an all-day holiday of the team or of every team' do
      TeamHoliday.create!(account: account, team: team, name: 'Feriado local', all_day: true, date: Date.new(2026, 12, 9))
      expect(team.open_at?(wednesday_noon)).to be(false)
      expect(team.open_at?(wednesday_noon + 1.day)).to be(true)

      TeamHoliday.create!(account: account, name: 'Feriado geral', all_day: true, date: Date.new(2026, 12, 10))
      expect(team.open_at?(wednesday_noon + 1.day)).to be(false)
    end

    it 'opens on an all-day holiday only in the team holiday hours' do
      TeamHoliday.create!(account: account, name: 'Natal', all_day: true, date: Date.new(2026, 12, 9))
      team.update!(business_hours: weekdays + [{ 'day_of_week' => 7, 'closed' => false, 'open' => '08:00', 'close' => '12:00' }])

      expect(team.open_at?(wednesday_noon.change(hour: 9))).to be(true)
      expect(team.open_at?(wednesday_noon.change(hour: 13))).to be(false)
      expect(team.open_at?(wednesday_noon + 1.day + 1.hour)).to be(true)
    end

    it 'uses the hours set on a holiday before the team holiday hours' do
      team.update!(business_hours: weekdays + [{ 'day_of_week' => 7, 'closed' => false, 'open' => '08:00', 'close' => '18:00' }])
      natal = TeamHoliday.create!(account: account, name: 'Natal', all_day: true, date: Date.new(2026, 12, 9),
                                  hours_mode: 'custom', open_time: '08:00', close_time: '11:00')

      expect(team.open_at?(wednesday_noon.change(hour: 10))).to be(true)
      expect(team.open_at?(wednesday_noon)).to be(false)

      natal.update!(hours_mode: 'closed')
      expect(team.open_at?(wednesday_noon.change(hour: 10))).to be(false)
    end

    it 'keeps a holiday period closed even with holiday hours' do
      team.update!(business_hours: weekdays + [{ 'day_of_week' => 7, 'closed' => false, 'open' => '00:00', 'close' => '23:59' }])
      TeamHoliday.create!(account: account, team: team, name: 'Recesso', all_day: false,
                          starts_at: wednesday_noon.change(hour: 10), ends_at: wednesday_noon.change(hour: 14))

      expect(team.open_at?(wednesday_noon)).to be(false)
    end

    it 'is closed only during a holiday period' do
      TeamHoliday.create!(account: account, team: team, name: 'Véspera', all_day: false,
                          starts_at: wednesday_noon.change(hour: 14), ends_at: wednesday_noon + 1.day)

      expect(team.open_at?(wednesday_noon)).to be(true)
      expect(team.open_at?(wednesday_noon.change(hour: 15))).to be(false)
      expect(team.open_at?(wednesday_noon + 1.day + 1.hour)).to be(true)
    end

    it 'ignores holidays of other teams' do
      other_team = create(:team, account: account)
      TeamHoliday.create!(account: account, team: other_team, name: 'Outro', all_day: true, date: Date.new(2026, 12, 9))

      expect(team.open_at?(wednesday_noon)).to be(true)
    end
  end

  describe 'validations' do
    it 'rejects closing before opening' do
      team.business_hours = [{ 'day_of_week' => 1, 'closed' => false, 'open' => '18:00', 'close' => '08:00' }]

      expect(team).not_to be_valid
    end

    it 'rejects malformed times and repeated days' do
      team.business_hours = [{ 'day_of_week' => 1, 'closed' => false, 'open' => '8h', 'close' => '18:00' }]
      expect(team).not_to be_valid

      team.business_hours = weekdays + [weekdays.first]
      expect(team).not_to be_valid
    end

    it 'rejects an unknown time zone' do
      team.business_hours_timezone = 'Mars/Base'

      expect(team).not_to be_valid
    end
  end
end
