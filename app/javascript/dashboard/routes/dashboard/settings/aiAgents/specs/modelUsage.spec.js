import { usageLevel, usageRate } from '../modelUsage';

describe('modelUsage', () => {
  it('hides the badge when every answer came from the main model', () => {
    expect(usageLevel({ total: 40, reserve: 0, failed: 0 })).toBeNull();
    expect(usageLevel(undefined)).toBeNull();
  });

  it('warns below the alert rate and alerts from it', () => {
    expect(usageLevel({ total: 40, reserve: 2, failed: 1 })).toBe('warn');
    expect(usageLevel({ total: 10, reserve: 1, failed: 1 })).toBe('alert');
    expect(usageRate({ total: 10, reserve: 1, failed: 1 })).toBe(20);
  });
});
