import format from 'date-fns/format';
import fromUnixTime from 'date-fns/fromUnixTime';
import parseISO from 'date-fns/parseISO';

export const DEFAULT_TIMEZONE = 'America/Bahia';
// Monday first, as agents read the week; values follow Date#getDay (0 = Sunday)
export const WEEK_DAYS = [1, 2, 3, 4, 5, 6, 0];
// The hours of all-day holidays, after the week: closed unless the team works on holidays
export const HOLIDAY_DAY = 7;

const DEFAULT_DAY = { closed: false, open: '08:00', close: '18:00' };
const DEFAULT_SATURDAY = { closed: false, open: '08:00', close: '12:00' };
const DEFAULT_SUNDAY = { closed: true, open: '08:00', close: '18:00' };

const defaultDay = dayOfWeek => {
  if (dayOfWeek === 0 || dayOfWeek === HOLIDAY_DAY) return DEFAULT_SUNDAY;
  if (dayOfWeek === 6) return DEFAULT_SATURDAY;
  return DEFAULT_DAY;
};

// One entry per day in WEEK_DAYS order and the holiday one last, filling what the team never saved
export const normalizeBusinessHours = (businessHours = []) =>
  [...WEEK_DAYS, HOLIDAY_DAY].map(dayOfWeek => {
    const saved = businessHours.find(day => day.day_of_week === dayOfWeek);
    return { day_of_week: dayOfWeek, ...defaultDay(dayOfWeek), ...saved };
  });

export const isDayRangeValid = day => day.closed || day.close > day.open;

const DATE_FORMAT = 'dd/MM/yyyy';
const DATE_TIME_FORMAT = 'dd/MM/yyyy HH:mm';
const DATE_TIME_INPUT_FORMAT = "yyyy-MM-dd'T'HH:mm";

export const holidayWhenLabel = holiday => {
  if (holiday.all_day) return format(parseISO(holiday.date), DATE_FORMAT);
  const start = format(fromUnixTime(holiday.starts_at), DATE_TIME_FORMAT);
  const end = format(fromUnixTime(holiday.ends_at), DATE_TIME_FORMAT);
  return `${start} → ${end}`;
};

// datetime-local inputs carry no time zone, so periods are converted from the
// browser's local time before they reach the server
export const HOLIDAY_SCOPES = ['national', 'state', 'municipal'];
export const BRAZIL_STATES = [
  'AC',
  'AL',
  'AP',
  'AM',
  'BA',
  'CE',
  'DF',
  'ES',
  'GO',
  'MA',
  'MT',
  'MS',
  'MG',
  'PA',
  'PB',
  'PR',
  'PE',
  'PI',
  'RJ',
  'RN',
  'RS',
  'RO',
  'RR',
  'SC',
  'SP',
  'SE',
  'TO',
];

// Where a holiday applies, for the list: "BA" for a state one, "Feira de Santana/BA" for a
// municipal one, nothing for a national one
export const holidayPlace = holiday => {
  if (holiday.holiday_scope === 'municipal') {
    return `${holiday.city}/${holiday.state}`;
  }
  return holiday.holiday_scope === 'state' ? holiday.state : '';
};

// An all-day holiday follows each team's holiday hours, closes every team it covers, or
// opens them in a special period
export const HOLIDAY_HOURS_MODES = ['team', 'closed', 'custom'];

const isCustomHours = form => form.allDay && form.hoursMode === 'custom';

export const isHolidayHoursValid = form =>
  !isCustomHours(form) ||
  (!!form.openTime && !!form.closeTime && form.closeTime > form.openTime);

export const holidayPayload = form => ({
  name: form.name.trim(),
  holiday_scope: form.scope,
  state: form.scope === 'national' ? null : form.state,
  city: form.scope === 'municipal' ? form.city.trim() : null,
  team_id: form.teamId || null,
  all_day: form.allDay,
  date: form.allDay ? form.date : null,
  starts_at: form.allDay ? null : new Date(form.startsAt).toISOString(),
  ends_at: form.allDay ? null : new Date(form.endsAt).toISOString(),
  hours_mode: form.allDay ? form.hoursMode : 'team',
  open_time: isCustomHours(form) ? form.openTime : null,
  close_time: isCustomHours(form) ? form.closeTime : null,
});

export const holidayToForm = holiday => ({
  name: holiday.name,
  scope: holiday.holiday_scope || 'national',
  state: holiday.state || '',
  city: holiday.city || '',
  teamId: holiday.team_id || '',
  allDay: holiday.all_day,
  date: holiday.date || '',
  startsAt: holiday.starts_at
    ? format(fromUnixTime(holiday.starts_at), DATE_TIME_INPUT_FORMAT)
    : '',
  endsAt: holiday.ends_at
    ? format(fromUnixTime(holiday.ends_at), DATE_TIME_INPUT_FORMAT)
    : '',
  hoursMode: holiday.hours_mode || 'team',
  openTime: holiday.open_time || '08:00',
  closeTime: holiday.close_time || '12:00',
});
