// Starting a conversation by number: which inboxes are offered, how the number is saved
export const CHANNEL_KINDS = ['all', 'official', 'unofficial'];
export const START_STATUSES = ['open', 'pending'];

const isOfficial = inbox => inbox.channel_type === 'Channel::Whatsapp';
const isUnofficial = inbox => !!inbox.whatsapp_qr_provider;

// A channel can start a conversation only while it is connected: an unofficial session
// that is down or connecting, or an official one that needs to sign in again, is left out
export const isInboxConnected = inbox => {
  if (inbox.whatsapp_qr_provider)
    return inbox.whatsapp_qr_status === 'connected';
  return !inbox.reauthorization_required;
};

// The unofficial session of hybrid mode only carries the official inbox's messages
export const startableInboxes = (inboxes, kind) =>
  inboxes.filter(inbox => {
    if (inbox.hybrid_transport || !isInboxConnected(inbox)) return false;
    if (kind === 'official') return isOfficial(inbox);
    if (kind === 'unofficial') return isUnofficial(inbox);
    return true;
  });

const FIRST_AREA_WITHOUT_NINTH = 31;
const BRAZIL = '55';

// A number typed without the country code, or with the long distance 0 (075 99251-1474),
// is a Brazilian one
export const normalizeTypedPhone = typed => {
  const digits = typed.replace(/\D/g, '').replace(/^0+/, '');
  if (digits.length === 10 || digits.length === 11) return `${BRAZIL}${digits}`;
  return digits;
};

// Same rule as Whatsapp::PhoneFormat: Brazilian mobiles of area codes 31 and up are
// WhatsApp accounts without the ninth digit
export const whatsappDigits = (digits, stripNinth) => {
  if (!stripNinth || digits.length !== 13 || !digits.startsWith('55')) {
    return digits;
  }
  const area = Number(digits.slice(2, 4));
  if (area < FIRST_AREA_WITHOUT_NINTH || digits[4] !== '9') return digits;
  return `${digits.slice(0, 4)}${digits.slice(5)}`;
};

export const formatBrazilianPhone = digits => {
  if (!digits.startsWith('55') || digits.length < 12) return `+${digits}`;
  const area = digits.slice(2, 4);
  const local = digits.slice(4);
  const split = local.length - 4;
  return `+55 ${area} ${local.slice(0, split)}-${local.slice(split)}`;
};

// Canned responses for a message that starts with "/"
export const matchingCannedResponses = (responses, text) => {
  if (!text.startsWith('/')) return [];
  const query = text.slice(1).toLowerCase();
  return responses
    .filter(item => item.short_code.toLowerCase().includes(query))
    .slice(0, 6);
};
