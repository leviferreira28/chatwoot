# Adds Brazil's national holidays of the current and the next year to an account that
# turned the automatic filling on. Each year is filled once, so a holiday the admin deleted
# is not added back.
class Holidays::NationalFillService
  pattr_initialize [:account!]

  def perform
    years = Array(account.national_holidays_years)
    missing = [Date.current.year, Date.current.year + 1] - years
    return if missing.empty?

    TeamHoliday.transaction do
      missing.each { |year| fill(year) }
      account.update!(national_holidays_years: (years + missing).last(5))
    end
  end

  private

  def fill(year)
    Holidays::BrazilNationalCalendar.for(year).each do |holiday|
      next if account.team_holidays.exists?(date: holiday[:date], team_id: nil)

      account.team_holidays.create!(name: holiday[:name], date: holiday[:date], all_day: true,
                                    holiday_scope: 'national', automatic: true)
    end
  end
end
