/* global axios */
import ApiClient from './ApiClient';

// "Transferir atendimentos" between inboxes of the same WhatsApp number (administrators)
class InboxMigrationAPI extends ApiClient {
  constructor() {
    super('', { accountScoped: true });
  }

  moveInbox(inboxId, targetInboxId) {
    return axios.post(`${this.url}inboxes/${inboxId}/conversation_migration`, {
      target_inbox_id: targetInboxId,
    });
  }

  moveConversations(conversationIds, targetInboxId) {
    return axios.post(`${this.url}conversation_migrations`, {
      conversation_ids: conversationIds,
      target_inbox_id: targetInboxId,
    });
  }
}

export default new InboxMigrationAPI();
