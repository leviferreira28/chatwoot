import { identityRows } from '../hubsoftIdentity';

describe('hubsoftIdentity', () => {
  it('lists the fields the customer has, in order, with the birth date as dd/mm/yyyy', () => {
    expect(
      identityRows({
        rg: '1234567',
        mother_name: 'Ana Silva',
        birth_date: '1990-05-20 00:00:00',
      })
    ).toEqual([
      { field: 'birth_date', value: '20/05/1990' },
      { field: 'mother_name', value: 'Ana Silva' },
      { field: 'rg', value: '1234567' },
    ]);
  });

  it('keeps a date already in the Brazilian format and handles no data', () => {
    expect(identityRows({ birth_date: '20/05/1990' })).toEqual([
      { field: 'birth_date', value: '20/05/1990' },
    ]);
    expect(identityRows(undefined)).toEqual([]);
  });
});
