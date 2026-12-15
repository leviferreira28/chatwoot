import {
  formatCurrency,
  formatDueDate,
  isOpenTicket,
  isOverdue,
  serviceOptionLabel,
  statusClass,
} from '../hubsoft';

describe('hubsoft helper', () => {
  it('formats money and due dates the Brazilian way', () => {
    expect(formatCurrency(99.9).replace(/\s/g, ' ')).toBe('R$ 99,90');
    expect(formatDueDate('2026-12-10')).toBe('10/12/2026');
    expect(formatDueDate('')).toBe('');
  });

  it('labels services by their short address, the plan only without one', () => {
    expect(
      serviceOptionLabel({
        address_short: 'Rua A, 161 - Centro',
        plan: 'Fibra 500',
      })
    ).toBe('Rua A, 161 - Centro');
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

describe('isOpenTicket', () => {
  it('keeps tickets still in progress', () => {
    expect(isOpenTicket({ status: 'Aguardando Análise' })).toBe(true);
    expect(isOpenTicket({ status: 'Pendente' })).toBe(true);
  });

  it('drops closed tickets', () => {
    expect(isOpenTicket({ status: 'Fechado' })).toBe(false);
    expect(isOpenTicket({ status: 'Finalizado' })).toBe(false);
    expect(isOpenTicket({ status: 'Cancelado' })).toBe(false);
  });
});
