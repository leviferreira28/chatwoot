import { formatCurrency, formatDueDate, statusClass } from '../hubsoft';

describe('hubsoft helper', () => {
  it('formats money and due dates the Brazilian way', () => {
    expect(formatCurrency(99.9).replace(/\s/g, ' ')).toBe('R$ 99,90');
    expect(formatDueDate('2026-12-10')).toBe('10/12/2026');
    expect(formatDueDate('')).toBe('');
  });

  it('colors service statuses', () => {
    expect(statusClass('servico_habilitado')).toContain('teal');
    expect(statusClass('servico_bloqueado')).toContain('ruby');
    expect(statusClass('servico_suspenso')).toContain('amber');
    expect(statusClass('outro')).toContain('slate');
  });
});
