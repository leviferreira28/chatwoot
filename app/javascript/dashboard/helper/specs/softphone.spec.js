import {
  normalizeDialNumber,
  contactSearchKey,
  formatCallDuration,
  sipDialNumber,
  whatsappDialNumber,
} from '../softphone';

describe('softphone helper', () => {
  it('removes the country code only from international numbers', () => {
    expect(normalizeDialNumber('+55 (75) 99931-8329', '55')).toBe(
      '75999318329'
    );
    expect(normalizeDialNumber('5575999318329', '55')).toBe('5575999318329');
    expect(normalizeDialNumber('+5575999318329', '')).toBe('5575999318329');
    expect(normalizeDialNumber('1002')).toBe('1002');
  });

  it('builds a contact search key from the last 8 digits', () => {
    expect(contactSearchKey('+5575999318329')).toBe('99318329');
    expect(contactSearchKey('7599318329')).toBe('99318329');
    expect(contactSearchKey('1002')).toBe('');
  });

  it('formats call durations as MM:SS', () => {
    expect(formatCallDuration(0)).toBe('00:00');
    expect(formatCallDuration(192)).toBe('03:12');
  });
});

describe('call numbers for the KzNet PBX', () => {
  it('dials the trunk with 0, area code and number', () => {
    expect(sipDialNumber('+55 75 99251-1474')).toBe('075992511474');
    expect(sipDialNumber('75992511474')).toBe('075992511474');
    expect(sipDialNumber('')).toBe('');
  });

  it('dials WhatsApp with the last four digits of the channel first', () => {
    expect(whatsappDialNumber('+5575992511474', '+55 75 98112-5149')).toBe(
      '514975992511474'
    );
    expect(whatsappDialNumber('+5575992511474', '')).toBe('');
  });
});
