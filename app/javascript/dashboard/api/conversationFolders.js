/* global axios */
import ApiClient from './ApiClient';

// "Minhas pastas": folders that group conversations (display ids)
class ConversationFoldersAPI extends ApiClient {
  constructor() {
    super('conversation_folders', { accountScoped: true });
  }

  addConversations(folderId, conversationIds) {
    return axios.post(`${this.url}/${folderId}/conversations`, {
      conversation_ids: conversationIds,
    });
  }

  removeConversations(folderId, conversationIds) {
    return axios.delete(`${this.url}/${folderId}/conversations`, {
      data: { conversation_ids: conversationIds },
    });
  }
}

export default new ConversationFoldersAPI();
