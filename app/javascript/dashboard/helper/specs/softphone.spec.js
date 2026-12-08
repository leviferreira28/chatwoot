import {
  normalizeDialNumber,
  contactSearchKey,
  formatCallDuration,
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
