/* global axios */
import ApiClient from './ApiClient';

// "Devoluções" report: conversations that went back to the queue from an agent
class ConversationReturnsAPI extends ApiClient {
  constructor() {
    super('conversation_returns', { accountScoped: true });
  }

  getReport({ since, until, userId, kind }) {
    return axios.get(this.url, {
      params: {
        since,
        until,
        user_id: userId || undefined,
        kind: kind || undefined,
      },
    });
  }
}

export default new ConversationReturnsAPI();
