import { INBOX_TYPES } from 'dashboard/helper/inbox';

// "Canais / Sessões" (like ZPRO's): every channel of the account with its connection
export const SESSION_STATUS = Object.freeze({
  CONNECTED: 'connected',
  CONNECTING: 'connecting',
  DISCONNECTED: 'disconnected',
  // Inbox inactivated: the QR session is paused with its keys kept
  PAUSED: 'paused',
});

export const VIEW_MODES = ['default', 'az', 'type', 'status', 'hybrid'];

const QR_ENGINE_KINDS = {
  zapo: 'zapo',
  evolution_api: 'evolution api',
  evolution_go: 'evolution go',
};

const CHANNEL_KINDS = {
  [INBOX_TYPES.WEB]: 'webchat',
  [INBOX_TYPES.FB]: 'facebook',
  [INBOX_TYPES.TWITTER]: 'x',
  [INBOX_TYPES.EMAIL]: 'email',
  [INBOX_TYPES.TELEGRAM]: 'telegram',
  [INBOX_TYPES.LINE]: 'line',
  [INBOX_TYPES.SMS]: 'sms',
  [INBOX_TYPES.INSTAGRAM]: 'instagram',
  [INBOX_TYPES.TIKTOK]: 'tiktok',
  [INBOX_TYPES.API]: 'api',
};

// Short channel kind shown under the name: the QR engine, "waba" for the official API…
export const channelKind = channel => {
  if (channel.provider)
    return QR_ENGINE_KINDS[channel.provider] || channel.provider;
  if (channel.channel_type === INBOX_TYPES.WHATSAPP) {
    return channel.inbox_provider === 'whatsapp_cloud' ? 'waba' : '360dialog';
  }
  if (channel.channel_type === INBOX_TYPES.TWILIO) {
    return channel.medium === 'whatsapp' ? 'twilio whatsapp' : 'twilio sms';
  }
  return CHANNEL_KINDS[channel.channel_type] || 'api';
};

// The inboxes of the store merged with their session status from the server
export const mergeChannelSessions = (inboxes, sessions) => {
  const byInbox = new Map(sessions.map(session => [session.inbox_id, session]));
  return inboxes.map(inbox => {
    const session = byInbox.get(inbox.id) || {};
    return {
      id: inbox.id,
      name: inbox.name,
      channel_type: inbox.channel_type,
      medium: inbox.medium,
      inbox_provider: inbox.provider,
      whatsapp_qr_provider: inbox.whatsapp_qr_provider,
      hybrid: !!inbox.hybrid_mode,
      status: session.status || SESSION_STATUS.CONNECTED,
      provider: session.provider || null,
      phone_number: session.phone_number || null,
      changed_at: session.changed_at || null,
      transport_for: session.transport_for || null,
    };
  });
};

const byName = (a, b) => a.name.localeCompare(b.name, 'pt-BR');
const STATUS_ORDER = [
  SESSION_STATUS.DISCONNECTED,
  SESSION_STATUS.PAUSED,
  SESSION_STATUS.CONNECTING,
  SESSION_STATUS.CONNECTED,
];

const groupBy = (channels, keyOf) => {
  const groups = new Map();
  channels.forEach(channel => {
    const key = keyOf(channel);
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(channel);
  });
  return [...groups.entries()].map(([key, items]) => ({ key, items }));
};

// Groups for each view mode; a single unnamed group when the view does not group
export const arrangeChannels = (channels, mode) => {
  if (mode === 'az') return [{ key: null, items: [...channels].sort(byName) }];
  if (mode === 'type') {
    return groupBy([...channels].sort(byName), channelKind).sort((a, b) =>
      a.key.localeCompare(b.key)
    );
  }
  if (mode === 'status') {
    return groupBy([...channels].sort(byName), channel => channel.status).sort(
      (a, b) => STATUS_ORDER.indexOf(a.key) - STATUS_ORDER.indexOf(b.key)
    );
  }
  if (mode === 'hybrid') {
    return [
      {
        key: null,
        items: channels.filter(
          channel => channel.hybrid || channel.transport_for
        ),
      },
    ];
  }
  return [{ key: null, items: [...channels].sort((a, b) => a.id - b.id) }];
};
