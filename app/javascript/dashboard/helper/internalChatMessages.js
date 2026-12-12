// Presentation of internal chat messages: day separators, consecutive messages of the same
// person grouped, links and @mentions in the text, and the "visto" ticks
export const GROUP_WINDOW_SECONDS = 5 * 60;
export const QUICK_REACTIONS = ['👍', '❤️', '😂', '😮', '😢', '🙏'];

const DAY_SECONDS = 86400;
const LINK_PATTERN = /(https?:\/\/[^\s]+)/;

const dayStart = timestamp => {
  const date = new Date(timestamp * 1000);
  date.setHours(0, 0, 0, 0);
  return date.getTime() / 1000;
};

// "TODAY", "YESTERDAY" or the date, for the separator between days
export const dayLabel = (timestamp, now = Date.now() / 1000) => {
  const days = Math.round((dayStart(now) - dayStart(timestamp)) / DAY_SECONDS);
  if (days === 0) return { key: 'TODAY' };
  if (days === 1) return { key: 'YESTERDAY' };
  const date = new Date(timestamp * 1000);
  return {
    date: `${String(date.getDate()).padStart(2, '0')}/${String(date.getMonth() + 1).padStart(2, '0')}/${date.getFullYear()}`,
  };
};

// Each message with whether a day separator comes before it and whether it starts a group
// (another sender, a new day or more than five minutes after the previous one)
export const arrangeMessages = messages =>
  messages.map((message, index) => {
    const previous = messages[index - 1];
    const newDay =
      !previous ||
      dayStart(previous.created_at) !== dayStart(message.created_at);
    const startsGroup =
      newDay ||
      previous.sender?.id !== message.sender?.id ||
      message.created_at - previous.created_at > GROUP_WINDOW_SECONDS;
    return { message, newDay, startsGroup };
  });

// Text split into plain parts, links and @mentions of the named colleagues
export const messageParts = (text, mentionNames = []) => {
  const names = mentionNames
    .filter(Boolean)
    .map(name => name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'))
    .sort((first, second) => second.length - first.length);
  const mentionPattern = names.length
    ? new RegExp(`(@(?:${names.join('|')}))`)
    : null;
  return (text || '')
    .split(LINK_PATTERN)
    .flatMap(part => {
      if (LINK_PATTERN.test(part)) return [{ type: 'link', value: part }];
      if (!mentionPattern) return [{ type: 'text', value: part }];
      return part.split(mentionPattern).map(piece => ({
        type: mentionPattern.test(piece) ? 'mention' : 'text',
        value: piece,
      }));
    })
    .filter(part => part.value);
};

// "read" once every other member read the room after the message was sent
export const readState = (message, readReceipts = {}) => {
  const readers = Object.values(readReceipts);
  if (!readers.length) return 'sent';
  return readers.every(readAt => readAt && readAt >= message.created_at)
    ? 'read'
    : 'sent';
};

// The word being typed after an "@", if the cursor is right after it
export const mentionQuery = (text, cursor) => {
  const match = text.slice(0, cursor).match(/(?:^|\s)@([\p{L}\d_]*)$/u);
  return match ? match[1] : null;
};
