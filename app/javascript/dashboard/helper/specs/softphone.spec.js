import {
  normalizeDialNumber,
  contactSearchKey,
  formatCallDuration,
  sipDialNumber,
  whatsappDialNumber,
  customerCallOptions,
  customerCallOptionsByChannel,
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

  it('puts back the ninth digit of mobile numbers saved without it', () => {
    expect(sipDialNumber('+557592511474')).toBe('075992511474');
    // Landlines keep their eight digits
    expect(sipDialNumber('+557532211474')).toBe('07532211474');
  });

  it('dials WhatsApp with the route identifier first', () => {
    expect(whatsappDialNumber('+557592511474', '5149')).toBe('514975992511474');
    expect(whatsappDialNumber('+5575992511474', '')).toBe('');
  });

  it('offers WhatsApp only when the PBX has the route', () => {
    expect(customerCallOptions('+5575992511474', '').map(o => o.key)).toEqual([
      'PHONE',
    ]);
    expect(
      customerCallOptions('+5575992511474', '5149').map(o => o.number)
    ).toEqual(['075992511474', '514975992511474']);
  });
});

describe('call options outside a conversation', () => {
  it('offers the phone line and WhatsApp through each channel with a route', () => {
    const options = customerCallOptionsByChannel('+5575992511474', [
      { id: 3, name: 'Suporte', route: '5149' },
      { id: 4, name: 'Comercial', route: '5150' },
    ]);
    expect(options.map(option => [option.key, option.number])).toEqual([
      ['PHONE', '075992511474'],
      ['WHATSAPP-3', '514975992511474'],
      ['WHATSAPP-4', '515075992511474'],
    ]);
    expect(options[1].channelName).toBe('Suporte');
  });
});
