# The month a quality audit covers, in the company's time (America/Bahia): by default the one
# before the current month, which is closed when the monthly run starts on day 1.
class QualityAudit::Period
  TIME_ZONE = 'America/Bahia'.freeze

  attr_reader :first_day

  def self.previous
    new(Time.current.in_time_zone(TIME_ZONE).to_date.prev_month.beginning_of_month)
  end

  # "2026-11" -> that month; nil for a malformed, current or future month
  def self.parse(month)
    first_day = Date.strptime(month.to_s, '%Y-%m')
    first_day < Time.current.in_time_zone(TIME_ZONE).to_date.beginning_of_month ? new(first_day) : nil
  rescue Date::Error
    nil
  end

  def initialize(first_day)
    @first_day = first_day.beginning_of_month
  end

  def last_day
    first_day.end_of_month
  end

  # The instants the month spans, for last-message dates
  def window
    zone = ActiveSupport::TimeZone[TIME_ZONE]
    zone.local(first_day.year, first_day.month, 1)...zone.local(last_day.next_day.year, last_day.next_day.month, 1)
  end

  # Fixed for the month: running it again draws the same conversations
  def seed
    first_day.strftime('%Y-%m')
  end
end
