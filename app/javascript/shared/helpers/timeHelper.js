import {
  format,
  isSameYear,
  isThisYear,
  isToday,
  isYesterday,
  fromUnixTime,
  formatDistanceToNow,
  differenceInDays,
} from 'date-fns';
import { ptBR } from 'date-fns/locale';

// KzNet: dates in the Brazilian way (13/12, 21:39) wherever the screens ask for the
// American one (Dec 13, 9:39 PM), in the dashboard and in the widget
const BRAZILIAN_PATTERNS = {
  'h:mm a': 'HH:mm',
  'LLL d, h:mm a': 'dd/MM, HH:mm',
  'LLL d y, h:mm a': 'dd/MM/yyyy, HH:mm',
  'LLL d yyyy, h:mm a': 'dd/MM/yyyy, HH:mm',
  'LLL d, yyyy hh:mm a': 'dd/MM/yyyy, HH:mm',
  'LLL d, yyyy': 'dd/MM/yyyy',
  'MMM d, yyyy': 'dd/MM/yyyy',
  'MMM d, yyyy · h:mm a': 'dd/MM/yyyy · HH:mm',
  'MMM d': 'dd/MM',
};
const brazilian = pattern => BRAZILIAN_PATTERNS[pattern] || pattern;

/**
 * Formats a Unix timestamp into a human-readable time format.
 * @param {number} time - Unix timestamp.
 * @param {string} [dateFormat='h:mm a'] - Desired format of the time.
 * @returns {string} Formatted time string.
 */
export const messageStamp = (time, dateFormat = 'h:mm a') => {
  const unixTime = fromUnixTime(time);
  return format(unixTime, brazilian(dateFormat));
};

/**
 * Provides a formatted timestamp, adjusting the format based on the current year.
 * @param {number} time - Unix timestamp.
 * @param {string} [dateFormat='MMM d, yyyy'] - Desired date format.
 * @returns {string} Formatted date string.
 */
export const messageTimestamp = (time, dateFormat = 'MMM d, yyyy') => {
  const messageTime = fromUnixTime(time);
  const now = new Date();
  const messageDate = format(messageTime, brazilian(dateFormat));
  if (!isSameYear(messageTime, now)) {
    return format(messageTime, brazilian('LLL d y, h:mm a'));
  }
  return messageDate;
};

/**
 * Formats a Unix timestamp relative to today: the time for today, a caller-
 * supplied label for yesterday, and a date otherwise. The yesterday label is
 * passed in so the caller keeps ownership of translation.
 * @param {number} time - Unix timestamp.
 * @param {string} yesterdayLabel - Localized label shown for yesterday.
 * @returns {string} Formatted timestamp string.
 */
export const relativeDayTimestamp = (time, yesterdayLabel) => {
  const date = fromUnixTime(time);
  if (isToday(date)) return format(date, brazilian('h:mm a'));
  if (isYesterday(date)) return yesterdayLabel;
  if (isThisYear(date)) return format(date, brazilian('MMM d'));
  return format(date, brazilian('MMM d, yyyy'));
};

/**
 * Converts a Unix timestamp to a relative time string (e.g., 3 hours ago).
 * @param {number} time - Unix timestamp.
 * @returns {string} Relative time string.
 */
export const dynamicTime = time => {
  const unixTime = fromUnixTime(time);
  return formatDistanceToNow(unixTime, { addSuffix: true, locale: ptBR });
};

/**
 * Formats a Unix timestamp into a specified date format.
 * @param {number} time - Unix timestamp.
 * @param {string} [dateFormat='MMM d, yyyy'] - Desired date format.
 * @returns {string} Formatted date string.
 */
export const dateFormat = (time, df = 'MMM d, yyyy') => {
  const unixTime = fromUnixTime(time);
  return format(unixTime, brazilian(df));
};

// Short units of the conversation list ("5min", "2h", "3d", "1 mês", "2 anos"); the
// English words stay understood for text that still comes in English
const SHORT_UNITS = [
  { pattern: /minut/, one: 'min', many: 'min' },
  { pattern: /hor|hour/, one: 'h', many: 'h' },
  { pattern: /dia|day/, one: 'd', many: 'd' },
  { pattern: /m[eê]s|meses|month/, one: ' mês', many: ' meses' },
  { pattern: /ano|year/, one: ' ano', many: ' anos' },
];
const LESS_THAN_A_MINUTE = /menos de um minuto|less than a minute/;

/**
 * Converts a relative time (e.g. "há cerca de 2 horas") into a short one ("2h"),
 * optionally as "há 2h".
 * @param {string} time - Relative time description.
 * @param {boolean} [withAgo=false] - Whether to prefix "há".
 * @returns {string} Shortened time description.
 */
export const shortTimestamp = (time, withAgo = false) => {
  if (LESS_THAN_A_MINUTE.test(time)) return 'agora';
  const amount = Number(time.match(/\d+/)?.[0] || 1);
  const unit = SHORT_UNITS.find(item => item.pattern.test(time));
  if (!unit) return time;
  const short = `${amount}${amount === 1 ? unit.one : unit.many}`;
  return withAgo ? `há ${short}` : short;
};

/**
 * Formats a duration in seconds into mm:ss or hh:mm:ss.
 * @param {number|string} durationInSeconds - Duration in seconds.
 * @returns {string} Formatted duration string. Empty string for invalid input.
 */
export const formatDuration = durationInSeconds => {
  if (durationInSeconds === null || durationInSeconds === undefined) return '';

  const totalSeconds = Number(durationInSeconds);
  if (Number.isNaN(totalSeconds) || totalSeconds < 0) return '';

  const hours = Math.floor(totalSeconds / 3600);
  const minutes = Math.floor((totalSeconds % 3600) / 60);
  const seconds = totalSeconds % 60;

  const mm = minutes.toString().padStart(2, '0');
  const ss = seconds.toString().padStart(2, '0');
  if (hours > 0) {
    return `${hours.toString().padStart(2, '0')}:${mm}:${ss}`;
  }
  return `${mm}:${ss}`;
};

/**
 * Calculates the difference in days between now and a given timestamp.
 * @param {Date} now - Current date/time.
 * @param {number} timestampInSeconds - Unix timestamp in seconds.
 * @returns {number} Number of days difference.
 */
export const getDayDifferenceFromNow = (now, timestampInSeconds) => {
  const date = new Date(timestampInSeconds * 1000);
  return differenceInDays(now, date);
};

/**
 * Checks if more than 24 hours have passed since a given timestamp.
 * Useful for determining if retry/refresh actions should be disabled.
 * @param {number} timestamp - Unix timestamp.
 * @returns {boolean} True if more than 24 hours have passed.
 */
export const hasOneDayPassed = timestamp => {
  if (!timestamp) return true; // Defensive check
  return getDayDifferenceFromNow(new Date(), timestamp) >= 1;
};
