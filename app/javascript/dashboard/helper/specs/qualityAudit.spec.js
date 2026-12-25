import {
  classOf,
  distributionParts,
  monthLabel,
  pastMonths,
} from '../qualityAudit';

describe('qualityAudit', () => {
  it('classifies the score with the audit bands', () => {
    expect(classOf(90)).toBe('Excelente');
    expect(classOf(89.9)).toBe('Bom');
    expect(classOf(50)).toBe('Regular');
    expect(classOf(49.9)).toBe('Critico');
    expect(classOf(null)).toBeNull();
  });

  it('lists the 12 months before the current one, newest first', () => {
    const months = pastMonths(new Date(2026, 0, 15));
    expect(months[0]).toBe('2025-12');
    expect(months).toHaveLength(12);
    expect(months[11]).toBe('2025-01');
    expect(monthLabel('2026-11-01')).toBe('11/2026');
  });

  it('splits the distribution in percentages', () => {
    const parts = distributionParts({
      Excelente: 1,
      Bom: 3,
      Regular: 0,
      Critico: 0,
    });
    expect(parts.map(part => part.percent)).toEqual([25, 75, 0, 0]);
  });
});
