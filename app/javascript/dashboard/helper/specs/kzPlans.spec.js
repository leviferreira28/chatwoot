import { formatPlanPrice, maskDocument, maskPhone } from '../kzPlans';

describe('kzPlans helpers', () => {
  it('formats prices in reais', () => {
    expect(formatPlanPrice(19990).replace(/\s/g, ' ')).toBe('R$ 199,90');
  });

  it('masks CPF, CNPJ and mobile numbers while typing', () => {
    expect(maskDocument('52998224725')).toBe('529.982.247-25');
    expect(maskDocument('11222333000181')).toBe('11.222.333/0001-81');
    expect(maskPhone('75991375419')).toBe('(75) 99137-5419');
    expect(maskPhone('7599')).toBe('(75) 99');
  });
});
