// Customer recurrence: how many other conversations the same number had in the period.
// The level climbs from green to red as the count grows.
export const RECURRENCE_PERIODS = [8, 15, 30, 90];
export const DEFAULT_RECURRENCE_DAYS = 30;
export const RECURRENCE_FULL_BAR = 5;

const LEVELS = [
  { min: 5, key: 'CRITICAL', bar: 'bg-n-ruby-9', text: 'text-n-ruby-11' },
  { min: 3, key: 'HIGH', bar: 'bg-n-amber-11', text: 'text-n-amber-12' },
  { min: 2, key: 'ATTENTION', bar: 'bg-n-amber-9', text: 'text-n-amber-11' },
  { min: 1, key: 'LOW', bar: 'bg-n-teal-9', text: 'text-n-teal-11' },
  { min: 0, key: 'NONE', bar: 'bg-n-teal-9', text: 'text-n-teal-11' },
];

export const recurrenceLevel = count =>
  LEVELS.find(level => count >= level.min);

export const recurrenceBarWidth = count =>
  `${Math.max(6, Math.min(count / RECURRENCE_FULL_BAR, 1) * 100)}%`;
