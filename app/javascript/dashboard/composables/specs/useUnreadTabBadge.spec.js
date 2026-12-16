import { unreadConversationCount } from '../useUnreadTabBadge';
import { titleWithCount } from 'dashboard/helper/AudioAlerts/faviconHelper';

describe('useUnreadTabBadge helpers', () => {
  it('counts open and pending conversations with unread messages', () => {
    const conversations = [
      { status: 'open', unread_count: 2 },
      { status: 'pending', unread_count: 1 },
      { status: 'open', unread_count: 0 },
      { status: 'resolved', unread_count: 4 },
    ];
    expect(unreadConversationCount(conversations)).toBe(2);
  });

  it('puts the counter in front of the title and removes it at zero', () => {
    expect(titleWithCount('KzChat', 3)).toBe('(3) KzChat');
    expect(titleWithCount('(3) KzChat', 120)).toBe('(99+) KzChat');
    expect(titleWithCount('(99+) KzChat', 0)).toBe('KzChat');
  });
});

describe('titleWithCount with the internal chat', () => {
  it('adds the unread internal chat messages after the conversations count', () => {
    expect(titleWithCount('KzChat', 3, 2)).toBe('(3) 💬2 KzChat');
    expect(titleWithCount('(3) 💬2 KzChat', 0, 4)).toBe('💬4 KzChat');
    expect(titleWithCount('(3) 💬2 KzChat', 1, 0)).toBe('(1) KzChat');
  });
});
