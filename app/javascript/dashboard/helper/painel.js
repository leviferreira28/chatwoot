export const PERIOD_PRESETS = [
  { key: 'TODAY', days: 0 },
  { key: 'DAYS_7', days: 7 },
  { key: 'DAYS_30', days: 30 },
  { key: 'DAYS_90', days: 90 },
];

export const MAX_PERIOD_DAYS = 92;
export const RECENT_PAGES_KEY = 'kz_recent_pages';
export const RECENT_PAGES_LIMIT = 6;
export const TOUR_DONE_KEY = 'kz_tour_done';

const DAY_MS = 24 * 60 * 60 * 1000;

const startOfDay = date => {
  const start = new Date(date);
  start.setHours(0, 0, 0, 0);
  return start;
};

// Period ending now; "today" starts at midnight, the others count back whole days
export const presetRange = (days, now = new Date()) => {
  const until = now;
  const since =
    days === 0 ? startOfDay(now) : startOfDay(new Date(now - (days - 1) * DAY_MS));
  return { since, until };
};

// From the date inputs (yyyy-mm-dd), whole days in the browser's time zone
export const customRange = (fromDate, toDate) => {
  const since = new Date(`${fromDate}T00:00:00`);
  const until = new Date(`${toDate}T23:59:59`);
  return { since, until };
};

export const isValidRange = ({ since, until }) =>
  since < until && until - since <= MAX_PERIOD_DAYS * DAY_MS;

export const toUnix = date => Math.floor(date.getTime() / 1000);

export const toDateInput = date => {
  const pad = value => String(value).padStart(2, '0');
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
};

// Percent change against the previous period; null when there is nothing to compare
export const percentChange = (current, previous) => {
  if (current === null || current === undefined) return null;
  if (!previous) return null;
  return Math.round(((current - previous) / previous) * 1000) / 10;
};

// 3725 → "1h 2min", 95 → "1min 35s", 40 → "40s"
export const humanDuration = totalSeconds => {
  if (totalSeconds === null || totalSeconds === undefined) return '—';
  const seconds = Math.max(0, Math.round(totalSeconds));
  const hours = Math.floor(seconds / 3600);
  const minutes = Math.floor((seconds % 3600) / 60);
  if (hours) return `${hours}h ${minutes}min`;
  if (minutes) return `${minutes}min ${seconds % 60}s`;
  return `${seconds}s`;
};

export const readRecentPages = storage => {
  try {
    return JSON.parse(storage.getItem(RECENT_PAGES_KEY)) || [];
  } catch (error) {
    return [];
  }
};

// Keeps the latest pages first, without repeats
export const rememberPage = (storage, page) => {
  const pages = readRecentPages(storage).filter(item => item.path !== page.path);
  const updated = [page, ...pages].slice(0, RECENT_PAGES_LIMIT);
  try {
    storage.setItem(RECENT_PAGES_KEY, JSON.stringify(updated));
  } catch (error) {
    // Storage can be full or blocked; recent pages are only a convenience
  }
  return updated;
};
