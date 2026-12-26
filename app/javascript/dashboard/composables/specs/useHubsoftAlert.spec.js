import { alertsFromCustomers, suspendedServiceFrom } from '../useHubsoftAlert';

const customers = [
  {
    alert: 'Cliente em negociação',
    services: [
      { id: 1, alert: 'Manutenção na rua' },
      { id: 2, alert: null },
      { id: 3, alert: 'Equipamento em comodato' },
    ],
  },
];

describe('alertsFromCustomers', () => {
  it("shows the saved service's alert and the customer's general one", () => {
    expect(alertsFromCustomers(customers, 1).map(alert => alert.text)).toEqual([
      'Manutenção na rua',
      'Cliente em negociação',
    ]);
    expect(alertsFromCustomers(customers, 2).map(alert => alert.text)).toEqual([
      'Cliente em negociação',
    ]);
  });

  it('shows every service alert while no service is chosen', () => {
    expect(
      alertsFromCustomers(customers, NaN).map(alert => alert.text)
    ).toEqual([
      'Manutenção na rua',
      'Equipamento em comodato',
      'Cliente em negociação',
    ]);
  });

  it('has nothing without a registration', () => {
    expect(alertsFromCustomers(undefined, 1)).toEqual([]);
  });

  it('shows nothing while several registrations wait for a choice', () => {
    const several = [...customers, { alert: 'Outro', services: [{ id: 9 }] }];
    expect(alertsFromCustomers(several, NaN)).toEqual([]);
    expect(alertsFromCustomers(several, 1).map(alert => alert.text)).toEqual([
      'Manutenção na rua',
      'Cliente em negociação',
    ]);
  });
});

describe('suspendedServiceFrom', () => {
  const suspended = { id: 1, status_key: 'suspenso_debito' };
  const active = { id: 2, status_key: 'servico_habilitado' };

  it('points out the saved service when suspended, or any suspended one while none is saved', () => {
    expect(
      suspendedServiceFrom([{ services: [suspended, active] }], 1)
    ).toEqual(suspended);
    expect(suspendedServiceFrom([{ services: [suspended, active] }], 2)).toBe(
      null
    );
    expect(suspendedServiceFrom([{ services: [suspended] }], NaN)).toEqual(
      suspended
    );
    expect(
      suspendedServiceFrom([{ services: [active, suspended] }], NaN)
    ).toEqual(suspended);
    expect(suspendedServiceFrom([{ services: [active] }], NaN)).toBe(null);
    expect(
      suspendedServiceFrom(
        [{ services: [suspended] }, { services: [active] }],
        NaN
      )
    ).toBe(null);
  });
});
