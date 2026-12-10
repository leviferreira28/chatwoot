// The Fechados tab of the conversation list loads only the most recent resolved
// conversations, so the list stays light; each account sets how many
export const CLOSED_TAB = 'closed';
export const DEFAULT_CLOSED_LIMIT = 50;
export const MIN_CLOSED_LIMIT = 10;
export const MAX_CLOSED_LIMIT = 500;

export const closedConversationsLimit = account => {
  const value = Number(account?.settings?.closed_conversations_limit);
  if (!Number.isInteger(value)) return DEFAULT_CLOSED_LIMIT;
  return Math.min(Math.max(value, MIN_CLOSED_LIMIT), MAX_CLOSED_LIMIT);
};
