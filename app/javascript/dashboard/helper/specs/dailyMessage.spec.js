import { dailyMessageKey } from '../dailyMessage';

describe('dailyMessageKey', () => {
  it('keeps the message for the whole day and changes it the next day', () => {
    const morning = new Date(2026, 11, 13, 8, 0);
    const night = new Date(2026, 11, 13, 23, 59);
    const tomorrow = new Date(2026, 11, 14, 8, 0);

    expect(dailyMessageKey(morning)).toBe(dailyMessageKey(night));
    expect(dailyMessageKey(tomorrow)).not.toBe(dailyMessageKey(morning));
    expect(dailyMessageKey(morning)).toMatch(/^M\d{2}$/);
  });
});
