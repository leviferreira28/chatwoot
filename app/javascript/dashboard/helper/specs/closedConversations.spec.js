import {
  closedConversationsLimit,
  DEFAULT_CLOSED_LIMIT,
} from '../closedConversations';

describe('closedConversationsLimit', () => {
  it('uses 50 until the account sets a limit', () => {
    expect(closedConversationsLimit({ settings: {} })).toBe(
      DEFAULT_CLOSED_LIMIT
    );
    expect(closedConversationsLimit(null)).toBe(DEFAULT_CLOSED_LIMIT);
  });

  it('keeps the limit between 10 and 500', () => {
    const limit = value => ({
      settings: { closed_conversations_limit: value },
    });
    expect(closedConversationsLimit(limit(120))).toBe(120);
    expect(closedConversationsLimit(limit(2))).toBe(10);
    expect(closedConversationsLimit(limit(9000))).toBe(500);
  });
});
