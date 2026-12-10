import { sortPinnedFirst } from '../useConversationMarks';

describe('sortPinnedFirst', () => {
  const conversations = [{ id: 1 }, { id: 2 }, { id: 3 }, { id: 4 }];

  it('puts pinned conversations on top in pin order and keeps the rest', () => {
    expect(sortPinnedFirst(conversations, [3, 1]).map(c => c.id)).toEqual([
      3, 1, 2, 4,
    ]);
  });

  it('leaves the list alone without pins', () => {
    expect(sortPinnedFirst(conversations, [])).toBe(conversations);
  });
});
