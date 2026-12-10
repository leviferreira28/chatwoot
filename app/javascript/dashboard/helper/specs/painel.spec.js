import {
  humanDuration,
  isValidRange,
  percentChange,
  presetRange,
  readRecentPages,
  rememberPage,
} from '../painel';

const memoryStorage = () => {
  const data = {};
  return {
    getItem: key => data[key] ?? null,
    setItem: (key, value) => {
      data[key] = value;
    },
  };
};

describe('painel helpers', () => {
  it('formats durations the ZPRO way', () => {
    expect(humanDuration(3725)).toBe('1h 2min');
    expect(humanDuration(95)).toBe('1min 35s');
    expect(humanDuration(40)).toBe('40s');
    expect(humanDuration(null)).toBe('—');
  });

  it('compares with the previous period', () => {
    expect(percentChange(110, 100)).toBe(10);
    expect(percentChange(5, 0)).toBeNull();
  });

  it('builds preset periods and validates their size', () => {
    const now = new Date(2026, 11, 10, 15, 0);
    const today = presetRange(0, now);
    expect(today.since.getHours()).toBe(0);
    expect(isValidRange(presetRange(90, now))).toBe(true);
    expect(isValidRange({ since: new Date(2026, 0, 1), until: now })).toBe(false);
  });

  it('remembers recent pages without repeats', () => {
    const storage = memoryStorage();
    rememberPage(storage, { path: '/a', title: 'A' });
    rememberPage(storage, { path: '/b', title: 'B' });
    rememberPage(storage, { path: '/a', title: 'A' });
    expect(readRecentPages(storage).map(page => page.path)).toEqual(['/a', '/b']);
  });
});
