import {
  clearContractSigned,
  hasContractSigned,
  markContractSigned,
} from '../useContractSigned';

describe('useContractSigned', () => {
  it('keeps the dot of a signed contract until the Contratos tab is opened', () => {
    markContractSigned(42);
    markContractSigned('42');

    expect(hasContractSigned(42)).toBe(true);
    expect(JSON.parse(localStorage.getItem('kzchat.contract_signed'))).toEqual([
      42,
    ]);

    clearContractSigned(42);
    expect(hasContractSigned(42)).toBe(false);
  });
});
