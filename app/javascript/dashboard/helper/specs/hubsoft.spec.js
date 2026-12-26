import {
  debtSummary,
  formatCurrency,
  formatDueDate,
  isOverdue,
  planSpeeds,
  serviceOptionLabel,
  statusClass,
  phoneInRegistration,
} from '../hubsoft';

describe('hubsoft helper', () => {
  it('formats money and due dates the Brazilian way', () => {
    expect(formatCurrency(99.9).replace(/\s/g, ' ')).toBe('R$ 99,90');
    expect(formatDueDate('2026-12-10')).toBe('10/12/2026');
    expect(formatDueDate('')).toBe('');
  });

  it('labels services by id and short address, the plan only without one', () => {
    expect(
      serviceOptionLabel({
        id: 4321,
        address_short: 'Rua A, 161 - Centro',
        plan: 'Fibra 500',
      })
    ).toBe('4321 · Rua A, 161 - Centro');
    expect(serviceOptionLabel({ plan: 'Fibra 500' })).toBe('Fibra 500');
  });

  it('colors service statuses', () => {
    expect(statusClass('servico_habilitado')).toContain('teal');
    expect(statusClass('servico_bloqueado')).toContain('ruby');
    expect(statusClass('servico_suspenso')).toContain('amber');
    expect(statusClass('outro')).toContain('slate');
  });

  it('spots late invoices', () => {
    expect(isOverdue({ status: 'vencido' })).toBe(true);
    expect(isOverdue({ status: 'Vencida' })).toBe(true);
    expect(isOverdue({ status: 'aguardando_pagamento' })).toBe(false);
    expect(isOverdue({})).toBe(false);
  });

  it('keeps dates HubSoft already sends as DD/MM/YYYY', () => {
    expect(formatDueDate('10/12/2026')).toBe('10/12/2026');
  });
});

describe('debtSummary', () => {
  it('adds up overdue invoices and counts days since the oldest one', () => {
    const invoices = [
      { status: 'vencido', amount: '99.90', due_date: '2026-11-23' },
      { status: 'vencido', amount: 89.9, due_date: '2026-12-10' },
      { status: 'aberto', amount: 99.9, due_date: '2027-01-10' },
    ];
    expect(debtSummary(invoices, new Date(2026, 11, 16))).toEqual({
      overdueCount: 2,
      overdueTotal: 189.8,
      oldestDueDate: '2026-11-23',
      daysOverdue: 23,
    });
    expect(debtSummary([], new Date(2026, 11, 16)).daysOverdue).toBe(0);
  });

  it('reads due dates HubSoft sends as DD/MM/YYYY', () => {
    const invoices = [
      { status: 'vencido', amount: 230, due_date: '10/12/2026' },
      { status: 'vencido', amount: 99.9, due_date: '23/11/2026' },
    ];
    const summary = debtSummary(invoices, new Date(2026, 11, 16));
    expect(summary.oldestDueDate).toBe('2026-11-23');
    expect(summary.daysOverdue).toBe(23);
  });
});

describe('planSpeeds', () => {
  it('shows download and upload, and nothing without them', () => {
    expect(planSpeeds({ download: '60 Mb', upload: '30 Mb' })).toBe(
      '↓ 60 Mb · ↑ 30 Mb'
    );
    expect(planSpeeds({})).toBe('');
  });
});

describe('phoneInRegistration', () => {
  it('finds the number however it was written, with or without +55 and the ninth digit', () => {
    expect(phoneInRegistration('+5575991234567', ['(75) 9123-4567'])).toBe(
      true
    );
    expect(phoneInRegistration('+5575991234567', ['75 99123-4567', ''])).toBe(
      true
    );
  });

  it('points out a number that is not in the registration, and stays quiet without phones', () => {
    expect(phoneInRegistration('+5575991234567', ['(71) 99123-4567'])).toBe(
      false
    );
    expect(phoneInRegistration('+5575991234567', ['75988887777'])).toBe(false);
    expect(phoneInRegistration('+5575991234567', [])).toBe(true);
  });
});
