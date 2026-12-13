import {
  formatBrazilianPhone,
  matchingCannedResponses,
  normalizeTypedPhone,
  startableInboxes,
  whatsappDigits,
} from '../quickStart';

describe('startableInboxes', () => {
  const inboxes = [
    { id: 1, channel_type: 'Channel::Whatsapp' },
    {
      id: 2,
      channel_type: 'Channel::Api',
      whatsapp_qr_provider: 'zapo',
      whatsapp_qr_status: 'connected',
    },
    {
      id: 3,
      channel_type: 'Channel::Api',
      whatsapp_qr_provider: 'zapo',
      hybrid_transport: true,
    },
    { id: 4, channel_type: 'Channel::Email' },
    {
      id: 5,
      channel_type: 'Channel::Api',
      whatsapp_qr_provider: 'evolution_go',
      whatsapp_qr_status: 'disconnected',
    },
    {
      id: 6,
      channel_type: 'Channel::Whatsapp',
      reauthorization_required: true,
    },
  ];

  it('filters by kind and never offers the hybrid transport', () => {
    expect(startableInboxes(inboxes, 'all').map(i => i.id)).toEqual([1, 2, 4]);
    expect(startableInboxes(inboxes, 'official').map(i => i.id)).toEqual([1]);
    expect(startableInboxes(inboxes, 'unofficial').map(i => i.id)).toEqual([2]);
  });

  it('leaves out channels that are not connected', () => {
    const ids = startableInboxes(inboxes, 'all').map(i => i.id);
    expect(ids).not.toContain(5);
    expect(ids).not.toContain(6);
  });
});

describe('whatsappDigits', () => {
  it('drops the ninth digit of area codes 31 and up when the filter is on', () => {
    expect(whatsappDigits('5575992511474', true)).toBe('557592511474');
    expect(whatsappDigits('5511992511474', true)).toBe('5511992511474');
    expect(whatsappDigits('5575992511474', false)).toBe('5575992511474');
  });

  it('adds the country code to a number typed with the long distance 0 or without it', () => {
    expect(normalizeTypedPhone('075 99251-1474')).toBe('5575992511474');
    expect(normalizeTypedPhone('(75) 9251-1474')).toBe('557592511474');
    expect(normalizeTypedPhone('+55 75 99251-1474')).toBe('5575992511474');
  });

  it('formats the number to show the agent', () => {
    expect(formatBrazilianPhone('557592511474')).toBe('+55 75 9251-1474');
  });
});

describe('matchingCannedResponses', () => {
  it('lists canned responses for a message that starts with a slash', () => {
    const responses = [{ short_code: 'boleto' }, { short_code: 'oi' }];
    expect(matchingCannedResponses(responses, '/bol')).toEqual([
      { short_code: 'boleto' },
    ]);
    expect(matchingCannedResponses(responses, 'bol')).toEqual([]);
  });
});
