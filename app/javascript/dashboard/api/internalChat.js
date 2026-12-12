/* global axios */
import ApiClient from './ApiClient';

class InternalChatAPI extends ApiClient {
  constructor() {
    super('internal_chat/rooms', { accountScoped: true });
  }

  getRooms() {
    return axios.get(this.url);
  }

  getRoom(roomId) {
    return axios.get(`${this.url}/${roomId}`);
  }

  createDirect(userId) {
    return axios.post(this.url, { room_type: 'direct', user_id: userId });
  }

  createGroup({ name, userIds }) {
    return axios.post(this.url, {
      room_type: 'group',
      name,
      user_ids: userIds,
    });
  }

  updateGroup(roomId, { name, addUserIds, removeUserIds }) {
    return axios.patch(`${this.url}/${roomId}`, {
      name,
      add_user_ids: addUserIds,
      remove_user_ids: removeUserIds,
    });
  }

  getMessages(roomId, { before, query } = {}) {
    return axios.get(`${this.url}/${roomId}/messages`, {
      params: { before, q: query },
    });
  }

  sendMessage(
    roomId,
    {
      content,
      sharedConversationId,
      replyToId,
      mentionedUserIds = [],
      files = [],
    }
  ) {
    const formData = new FormData();
    if (content) formData.append('content', content);
    if (sharedConversationId) {
      formData.append('shared_conversation_id', sharedConversationId);
    }
    if (replyToId) formData.append('reply_to_id', replyToId);
    mentionedUserIds.forEach(id => formData.append('mentioned_user_ids[]', id));
    files.forEach(file => formData.append('attachments[]', file));
    return axios.post(`${this.url}/${roomId}/messages`, formData);
  }

  editMessage(roomId, messageId, content) {
    return axios.patch(`${this.url}/${roomId}/messages/${messageId}`, {
      content,
    });
  }

  deleteMessage(roomId, messageId) {
    return axios.delete(`${this.url}/${roomId}/messages/${messageId}`);
  }

  react(roomId, messageId, emoji) {
    return axios.post(`${this.url}/${roomId}/messages/${messageId}/react`, {
      emoji,
    });
  }

  markRead(roomId) {
    return axios.post(`${this.url}/${roomId}/read`);
  }

  setTyping(roomId, typing) {
    return axios.post(`${this.url}/${roomId}/typing`, { typing });
  }
}

export default new InternalChatAPI();
