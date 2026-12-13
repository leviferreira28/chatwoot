import {
  auditDetailRows,
  auditDetailsText,
  formatAuditValue,
} from '../kzAudit';

describe('kzAudit helpers', () => {
  it('shows empty values as a dash and objects as JSON', () => {
    expect(formatAuditValue(null)).toBe('—');
    expect(formatAuditValue({ a: 1 })).toBe('{"a":1}');
    expect(formatAuditValue(false)).toBe('false');
  });

  it('turns details into before and after rows and CSV text', () => {
    const details = { name: ['suporte', 'Suporte'], role: [null, 'agent'] };

    expect(auditDetailRows(details)).toEqual([
      { field: 'name', before: 'suporte', after: 'Suporte' },
      { field: 'role', before: '—', after: 'agent' },
    ]);
    expect(auditDetailsText(details)).toBe(
      'name: suporte → Suporte; role: — → agent'
    );
  });
});
