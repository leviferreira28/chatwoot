// Conversation attribute that n8n (or the bot) may fill with its own protocol number
export const PROTOCOL_ATTRIBUTE = 'protocolo';

const SECONDS_PER_MINUTE = 60;
const SECONDS_PER_HOUR = 3600;
const SECONDS_PER_DAY = 86400;
const PROTOCOL_ID_DIGITS = 8;

const pad = (value, digits = 2) => String(value).padStart(digits, '0');

// "2d 3h 05min" / "1h 05min 09s" / "4min 09s" / "9s"
export const formatElapsed = totalSeconds => {
  const seconds = Math.max(0, Math.floor(totalSeconds || 0));
  const days = Math.floor(seconds / SECONDS_PER_DAY);
  const hours = Math.floor((seconds % SECONDS_PER_DAY) / SECONDS_PER_HOUR);
  const minutes = Math.floor((seconds % SECONDS_PER_HOUR) / SECONDS_PER_MINUTE);
  const rest = seconds % SECONDS_PER_MINUTE;

  if (days) return `${days}d ${hours}h ${pad(minutes)}min`;
  if (hours) return `${hours}h ${pad(minutes)}min ${pad(rest)}s`;
  if (minutes) return `${minutes}min ${pad(rest)}s`;
  return `${rest}s`;
};

// The bot's protocol when it set one, otherwise the opening date followed by the
// conversation number: 2026120900001042
export const conversationProtocol = chat => {
  const custom = chat?.custom_attributes?.[PROTOCOL_ATTRIBUTE];
  if (custom) return String(custom);
  if (!chat?.id || !chat?.created_at) return '';

  const openedAt = new Date(chat.created_at * 1000);
  const date = `${openedAt.getFullYear()}${pad(openedAt.getMonth() + 1)}${pad(openedAt.getDate())}`;
  return `${date}${pad(chat.id, PROTOCOL_ID_DIGITS)}`;
};
