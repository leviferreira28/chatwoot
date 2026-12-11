import { recurrenceLevel, recurrenceBarWidth } from '../recurrence';

describe('recurrenceLevel', () => {
  it('climbs from green to red with the count', () => {
    expect(recurrenceLevel(0).key).toBe('NONE');
    expect(recurrenceLevel(1).key).toBe('LOW');
    expect(recurrenceLevel(2).key).toBe('ATTENTION');
    expect(recurrenceLevel(4).key).toBe('HIGH');
    expect(recurrenceLevel(9).key).toBe('CRITICAL');
  });

  it('fills the bar at five conversations', () => {
    expect(recurrenceBarWidth(0)).toBe('6%');
    expect(recurrenceBarWidth(5)).toBe('100%');
    expect(recurrenceBarWidth(12)).toBe('100%');
  });
});
