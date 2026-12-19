# Weekly opening hours and holidays of a team. While a team is closed its conversations
# are not auto-assigned and customers get the team's out-of-office message. The entry with
# day_of_week HOLIDAY (7) holds the hours of all-day holidays: some teams work on holidays,
# others don't; without it a holiday closes the team. A holiday period always closes.
module TeamBusinessHours
  extend ActiveSupport::Concern

  TIME_OF_DAY_PATTERN = '^([01][0-9]|2[0-3]):[0-5][0-9]$'.freeze
  HOLIDAY = 7
  BUSINESS_HOURS_SCHEMA = {
    'type' => 'array',
    'maxItems' => 8,
    'items' => {
      'type' => 'object',
      'additionalProperties' => false,
      'required' => %w[day_of_week closed open close],
      'properties' => {
        'day_of_week' => { 'type' => 'integer', 'minimum' => 0, 'maximum' => 7 },
        'closed' => { 'type' => 'boolean' },
        'open' => { 'type' => 'string', 'pattern' => TIME_OF_DAY_PATTERN },
        'close' => { 'type' => 'string', 'pattern' => TIME_OF_DAY_PATTERN }
      }
    }
  }.freeze

  included do
    has_many :holidays, class_name: 'TeamHoliday', dependent: :destroy_async

    validates_with JsonSchemaValidator, schema: BUSINESS_HOURS_SCHEMA, attribute_resolver: ->(record) { record.business_hours }
    validate :validate_business_hours_timezone
    validate :validate_business_hours_days
  end

  def open_at?(time = Time.current)
    return true unless business_hours_enabled?

    local_time = time.in_time_zone(business_hours_timezone)
    return false if holidays_in_force.period_covering(time).exists?

    day = hours_of(local_time)
    return false if day.nil? || day['closed']

    current_minutes = (local_time.hour * 60) + local_time.min
    current_minutes.between?(minutes_of_day(day['open']), minutes_of_day(day['close']))
  end

  def closed_at?(time = Time.current)
    !open_at?(time)
  end

  # Conversations of a closed queue wait until it opens; agents can still take them. The
  # queue's hours are the team's own when set, otherwise the inbox's working hours.
  def auto_assign_now?(inbox = nil)
    allow_auto_assign.present? && queue_open?(inbox)
  end

  def queue_open?(inbox = nil)
    business_hours_enabled? ? open_at? : !inbox&.out_of_office?
  end

  private

  # The weekday's hours, or on an all-day holiday the holiday's own hours or else the
  # team's holiday entry (none: closed)
  def hours_of(local_time)
    holidays = holidays_in_force.all_day_on(local_time.to_date).to_a
    return business_hours.find { |entry| entry['day_of_week'] == local_time.wday } if holidays.empty?

    holiday_hours(holidays)
  end

  # The team's own holiday before a general one, and hours set on the holiday before the
  # team's holiday entry
  def holiday_hours(holidays)
    holiday = holidays.min_by { |item| [item.team_id ? 0 : 1, item.hours_mode == 'team' ? 1 : 0] }
    case holiday.hours_mode
    when 'closed' then nil
    when 'custom' then { 'closed' => false, 'open' => holiday.open_time, 'close' => holiday.close_time }
    else business_hours.find { |entry| entry['day_of_week'] == HOLIDAY }
    end
  end

  def holidays_in_force
    TeamHoliday.where(account_id: account_id, team_id: [nil, id])
  end

  def minutes_of_day(time_of_day)
    hours, minutes = time_of_day.split(':').map(&:to_i)
    (hours * 60) + minutes
  end

  def validate_business_hours_timezone
    return if ActiveSupport::TimeZone[business_hours_timezone.to_s]

    errors.add(:business_hours_timezone, I18n.t('teams.errors.invalid_timezone'))
  end

  def validate_business_hours_days
    return unless business_hours.is_a?(Array) && business_hours.all?(Hash)

    days = business_hours.pluck('day_of_week')
    errors.add(:business_hours, I18n.t('teams.errors.duplicate_business_day')) if days.uniq.size != days.size

    errors.add(:business_hours, I18n.t('teams.errors.close_before_open')) if business_hours.any? { |day| closes_before_opening?(day) }
  end

  def closes_before_opening?(day)
    return false if day['closed']
    return false unless day['open'].to_s.match?(TIME_OF_DAY_PATTERN) && day['close'].to_s.match?(TIME_OF_DAY_PATTERN)

    minutes_of_day(day['close']) <= minutes_of_day(day['open'])
  end
end
