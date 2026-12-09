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

  getMessages(roomId, { before } = {}) {
    return axios.get(`${this.url}/${roomId}/messages`, { params: { before } });
  }

  sendMessage(roomId, { content, sharedConversationId, files = [] }) {
    const formData = new FormData();
    if (content) formData.append('content', content);
    if (sharedConversationId) {
      formData.append('shared_conversation_id', sharedConversationId);
    }
    files.forEach(file => formData.append('attachments[]', file));
    return axios.post(`${this.url}/${roomId}/messages`, formData);
  }

  markRead(roomId) {
    return axios.post(`${this.url}/${roomId}/read`);
  }

  setTyping(roomId, typing) {
    return axios.post(`${this.url}/${roomId}/typing`, { typing });
  }
}

export default new InternalChatAPI();
