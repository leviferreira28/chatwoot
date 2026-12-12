import {
  handleInternalChatEvent,
  useInternalChat,
  INTERNAL_CHAT_EVENTS,
} from 'dashboard/composables/useInternalChat';

vi.mock('dashboard/api/internalChat', () => ({
  default: {
    markRead: vi.fn(() => Promise.resolve()),
    getRoom: vi.fn(() => Promise.resolve({ data: {} })),
  },
}));

describe('useInternalChat realtime handling', () => {
  const message = (id, roomId, senderId) => ({
    id,
    room_id: roomId,
    content: 'oi',
    created_at: id,
    sender: { id: senderId },
  });

  it('counts unread messages from others and raises a notification', () => {
    const chat = useInternalChat();
    chat.setCurrentUser(1);
    chat.rooms.value = [
      { id: 10, name: 'Maria', room_type: 'direct', unread_count: 0 },
    ];
    chat.activeRoomId.value = null;

    handleInternalChatEvent(
      INTERNAL_CHAT_EVENTS.MESSAGE_CREATED,
      message(5, 10, 2)
    );

    expect(chat.totalUnread.value).toBe(1);
    expect(chat.lastIncoming.value).toMatchObject({ id: 5, roomName: 'Maria' });
  });

  it('does not count my own messages', () => {
    const chat = useInternalChat();
    chat.setCurrentUser(1);
    chat.rooms.value = [
      { id: 10, name: 'Maria', room_type: 'direct', unread_count: 0 },
    ];

    handleInternalChatEvent(
      INTERNAL_CHAT_EVENTS.MESSAGE_CREATED,
      message(6, 10, 1)
    );

    expect(chat.totalUnread.value).toBe(0);
  });

  it('shows who is typing until they stop', () => {
    const chat = useInternalChat();
    handleInternalChatEvent(INTERNAL_CHAT_EVENTS.TYPING, {
      room_id: 10,
      user: { id: 2, name: 'Maria' },
      typing: true,
    });
    expect(chat.typingNames(10)).toEqual(['Maria']);

    handleInternalChatEvent(INTERNAL_CHAT_EVENTS.TYPING, {
      room_id: 10,
      user: { id: 2, name: 'Maria' },
      typing: false,
    });
    expect(chat.typingNames(10)).toEqual([]);
  });

  it('replaces an edited message and marks mentions of me', () => {
    const chat = useInternalChat();
    chat.setCurrentUser(1);
    chat.rooms.value = [
      { id: 30, name: 'Suporte', room_type: 'group', unread_count: 0 },
    ];
    chat.activeRoomId.value = null;
    chat.messagesByRoom.value = { 30: [] };

    handleInternalChatEvent(INTERNAL_CHAT_EVENTS.MESSAGE_CREATED, {
      ...message(5, 30, 2),
      mentioned_user_ids: [1],
    });
    expect(chat.rooms.value[0].mentioned).toBe(true);

    handleInternalChatEvent(INTERNAL_CHAT_EVENTS.MESSAGE_UPDATED, {
      ...message(5, 30, 2),
      content: 'editada',
    });
    expect(chat.messagesByRoom.value[30][0].content).toBe('editada');
  });

  it('keeps when each colleague read the room', () => {
    const chat = useInternalChat();
    chat.rooms.value = [{ id: 40, read_receipts: { 2: 10 }, unread_count: 0 }];

    handleInternalChatEvent(INTERNAL_CHAT_EVENTS.ROOM_READ, {
      room_id: 40,
      user_id: 2,
      last_read_at: 99,
    });

    expect(chat.rooms.value[0].read_receipts).toEqual({ 2: 99 });
  });
});
