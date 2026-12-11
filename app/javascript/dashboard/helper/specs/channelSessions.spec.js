import {
  arrangeChannels,
  channelKind,
  mergeChannelSessions,
} from '../channelSessions';

const inboxes = [
  { id: 3, name: 'Zapo', channel_type: 'Channel::Api' },
  {
    id: 1,
    name: 'WABA',
    channel_type: 'Channel::Whatsapp',
    provider: 'whatsapp_cloud',
    hybrid_mode: true,
  },
  { id: 2, name: 'Chat', channel_type: 'Channel::WebWidget' },
];
const sessions = [
  {
    inbox_id: 3,
    status: 'disconnected',
    provider: 'zapo',
    transport_for: 'WABA',
  },
  { inbox_id: 1, status: 'connected' },
];

describe('channel sessions', () => {
  const channels = mergeChannelSessions(inboxes, sessions);

  it('names the kind of channel, the QR engine first', () => {
    expect(channels.map(channelKind)).toEqual(['zapo', 'waba', 'webchat']);
  });

  it('lists by number, by name, by status and only hybrids', () => {
    expect(
      arrangeChannels(channels, 'default')[0].items.map(c => c.id)
    ).toEqual([1, 2, 3]);
    expect(arrangeChannels(channels, 'az')[0].items.map(c => c.name)).toEqual([
      'Chat',
      'WABA',
      'Zapo',
    ]);
    expect(arrangeChannels(channels, 'status').map(group => group.key)).toEqual(
      ['disconnected', 'connected']
    );
    expect(arrangeChannels(channels, 'hybrid')[0].items.map(c => c.id)).toEqual(
      [3, 1]
    );
  });
});
