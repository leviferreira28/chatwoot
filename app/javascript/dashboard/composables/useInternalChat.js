import { computed, ref } from 'vue';
import InternalChatAPI from 'dashboard/api/internalChat';

export const INTERNAL_CHAT_EVENTS = {
  MESSAGE_CREATED: 'internal_chat.message.created',
  ROOM_UPDATED: 'internal_chat.room.updated',
  TYPING: 'internal_chat.typing',
  MESSAGE_UPDATED: 'internal_chat.message.updated',
  ROOM_READ: 'internal_chat.room.read',
};

const TYPING_EXPIRY_MS = 6000;

// Shared by the chat page, the floating notifier and the realtime connector
const rooms = ref([]);
const messagesByRoom = ref({});
const typingByRoom = ref({});
const activeRoomId = ref(null);
const lastIncoming = ref(null);
const isWindowOpen = ref(false);
let currentUserId = null;

const sortRooms = () => {
  rooms.value = [...rooms.value].sort(
    (first, second) =>
      (second.last_message_at || 0) - (first.last_message_at || 0)
  );
};

const upsertRoom = room => {
  const index = rooms.value.findIndex(item => item.id === room.id);
  if (index === -1) {
    rooms.value = [...rooms.value, room];
  } else {
    rooms.value.splice(index, 1, room);
  }
  sortRooms();
};

const fetchRooms = async () => {
  const response = await InternalChatAPI.getRooms();
  rooms.value = response.data.payload;
};

const refreshRoom = async roomId => {
  const response = await InternalChatAPI.getRoom(roomId);
  upsertRoom(response.data);
};

const markRead = roomId => {
  const room = rooms.value.find(item => item.id === roomId);
  if (room) {
    room.unread_count = 0;
    room.mentioned = false;
  }
  return InternalChatAPI.markRead(roomId);
};

const appendMessage = message => {
  const current = messagesByRoom.value[message.room_id];
  if (!current) return;
  if (current.some(item => item.id === message.id)) return;
  messagesByRoom.value[message.room_id] = [...current, message];
};

const onMessageCreated = message => {
  appendMessage(message);
  const room = rooms.value.find(item => item.id === message.room_id);
  if (!room) {
    refreshRoom(message.room_id);
    return;
  }
  room.last_message = message;
  room.last_message_at = message.created_at;
  const isMine = message.sender?.id === currentUserId;
  const isViewing = activeRoomId.value === message.room_id && !document.hidden;
  if (!isMine && isViewing) {
    markRead(message.room_id);
  } else if (!isMine) {
    room.unread_count += 1;
    lastIncoming.value = {
      ...message,
      roomName: room.name,
      roomType: room.room_type,
      mentionsMe: (message.mentioned_user_ids || []).includes(currentUserId),
    };
    if (lastIncoming.value.mentionsMe) room.mentioned = true;
  }
  sortRooms();
};

// Edited, deleted or reacted to: replace it where it is shown
const onMessageUpdated = message => {
  const current = messagesByRoom.value[message.room_id];
  if (current) {
    messagesByRoom.value[message.room_id] = current.map(item =>
      item.id === message.id ? message : item
    );
  }
  const room = rooms.value.find(item => item.id === message.room_id);
  if (room?.last_message?.id === message.id) room.last_message = message;
};

const onRoomRead = ({ room_id: roomId, user_id: userId, last_read_at: at }) => {
  const room = rooms.value.find(item => item.id === roomId);
  if (room) room.read_receipts = { ...room.read_receipts, [userId]: at };
};

const onTyping = ({ room_id: roomId, user, typing }) => {
  const typers = { ...(typingByRoom.value[roomId] || {}) };
  if (typing) {
    typers[user.id] = { name: user.name, until: Date.now() + TYPING_EXPIRY_MS };
  } else {
    delete typers[user.id];
  }
  typingByRoom.value = { ...typingByRoom.value, [roomId]: typers };
};

// Called by the ActionCable connector for every internal chat event
export const handleInternalChatEvent = (eventName, data) => {
  if (eventName === INTERNAL_CHAT_EVENTS.MESSAGE_CREATED)
    onMessageCreated(data);
  if (eventName === INTERNAL_CHAT_EVENTS.ROOM_UPDATED)
    refreshRoom(data.room_id);
  if (eventName === INTERNAL_CHAT_EVENTS.TYPING) onTyping(data);
  if (eventName === INTERNAL_CHAT_EVENTS.MESSAGE_UPDATED)
    onMessageUpdated(data);
  if (eventName === INTERNAL_CHAT_EVENTS.ROOM_READ) onRoomRead(data);
};

export function useInternalChat() {
  const totalUnread = computed(() =>
    rooms.value.reduce((total, room) => total + room.unread_count, 0)
  );
  const activeRoom = computed(() =>
    rooms.value.find(room => room.id === activeRoomId.value)
  );

  const setCurrentUser = userId => {
    currentUserId = userId;
  };

  const openRoom = async roomId => {
    activeRoomId.value = roomId;
    if (!roomId) return;
    const response = await InternalChatAPI.getMessages(roomId);
    messagesByRoom.value = {
      ...messagesByRoom.value,
      [roomId]: response.data.payload,
    };
    markRead(roomId);
  };

  const loadOlder = async roomId => {
    const current = messagesByRoom.value[roomId] || [];
    if (!current.length) return 0;
    const response = await InternalChatAPI.getMessages(roomId, {
      before: current[0].id,
    });
    messagesByRoom.value[roomId] = [...response.data.payload, ...current];
    return response.data.payload.length;
  };

  const sendMessage = async (roomId, payload) => {
    const response = await InternalChatAPI.sendMessage(roomId, payload);
    onMessageCreated(response.data);
  };

  const editMessage = async (roomId, messageId, content) => {
    const response = await InternalChatAPI.editMessage(
      roomId,
      messageId,
      content
    );
    onMessageUpdated(response.data);
  };

  const deleteMessage = async (roomId, messageId) => {
    const response = await InternalChatAPI.deleteMessage(roomId, messageId);
    onMessageUpdated(response.data);
  };

  const react = async (roomId, messageId, emoji) => {
    const response = await InternalChatAPI.react(roomId, messageId, emoji);
    onMessageUpdated(response.data);
  };

  const searchMessages = async (roomId, query) => {
    const response = await InternalChatAPI.getMessages(roomId, { query });
    return response.data.payload;
  };

  const startDirect = async userId => {
    const response = await InternalChatAPI.createDirect(userId);
    upsertRoom(response.data);
    return response.data;
  };

  const createGroup = async payload => {
    const response = await InternalChatAPI.createGroup(payload);
    upsertRoom(response.data);
    return response.data;
  };

  const typingNames = roomId =>
    Object.values(typingByRoom.value[roomId] || {})
      .filter(typer => typer.until > Date.now())
      .map(typer => typer.name);

  return {
    rooms,
    messagesByRoom,
    activeRoomId,
    activeRoom,
    lastIncoming,
    isWindowOpen,
    totalUnread,
    setCurrentUser,
    fetchRooms,
    openRoom,
    loadOlder,
    sendMessage,
    editMessage,
    deleteMessage,
    react,
    searchMessages,
    startDirect,
    createGroup,
    markRead,
    typingNames,
    setTyping: (roomId, typing) =>
      InternalChatAPI.setTyping(roomId, typing).catch(() => {}),
  };
}
