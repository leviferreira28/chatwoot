import { identityRows } from '../hubsoftIdentity';

describe('hubsoftIdentity', () => {
  it('lists mother, birth date and CPF in order, formatted for reading', () => {
    expect(
      identityRows({
        document: '12345678901',
        mother_name: 'Ana Silva',
        birth_date: '1990-05-20 00:00:00',
      })
    ).toEqual([
      { field: 'mother_name', value: 'Ana Silva' },
      { field: 'birth_date', value: '20/05/1990' },
      { field: 'document', value: '123.456.789-01' },
    ]);
  });

  it('keeps a date already in the Brazilian format and handles no data', () => {
    expect(identityRows({ birth_date: '20/05/1990' })).toEqual([
      { field: 'birth_date', value: '20/05/1990' },
    ]);
    expect(identityRows(undefined)).toEqual([]);
  });
});
