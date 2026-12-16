import {
  dailyBars,
  formatMoney,
  formatUsd,
  linkedShare,
  officialTotal,
} from '../metaReport';

describe('metaReport helpers', () => {
  it('adds up the official messages and the linked share', () => {
    expect(officialTotal({ SERVICE: 3, MARKETING: 1 })).toBe(4);
    expect(linkedShare(12, { SERVICE: 3, MARKETING: 1 })).toBe(75);
    expect(linkedShare(0, {})).toBe(0);
  });

  it('formats dollars the Brazilian way', () => {
    expect(formatUsd(1.5).replace(/\s/g, ' ')).toBe('US$ 1,50');
    expect(formatMoney(0.72, 'BRL').replace(/\s/g, ' ')).toBe('R$ 0,72');
  });

  it('sizes the day bars against the busiest day', () => {
    const [first, second] = dailyBars([
      { day: '2026-12-01', linked: 2, official: 2 },
      { day: '2026-12-02', linked: 1, official: 0 },
    ]);
    expect(first.linkedPercent).toBe(50);
    expect(second.linkedPercent).toBe(25);
  });
});
