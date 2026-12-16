import { alertsFromCustomers } from '../useHubsoftAlert';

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
});
