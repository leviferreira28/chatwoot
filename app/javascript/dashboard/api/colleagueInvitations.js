/* global axios */
import ApiClient from './ApiClient';

// "Convidar colega": invitations into a conversation and the answers of who was invited
class ColleagueInvitationsAPI extends ApiClient {
  constructor() {
    super('colleague_invitations', { accountScoped: true });
  }

  mine() {
    return axios.get(this.url);
  }

  accept(id) {
    return axios.post(`${this.url}/${id}/accept`);
  }

  decline(id) {
    return axios.post(`${this.url}/${id}/decline`);
  }

  conversationUrl(conversationId) {
    return `${this.baseUrl()}/conversations/${conversationId}/colleague_invitations`;
  }

  pending(conversationId) {
    return axios.get(this.conversationUrl(conversationId));
  }

  invite(conversationId, userIds) {
    return axios.post(this.conversationUrl(conversationId), {
      user_ids: userIds,
    });
  }

  cancel(conversationId, id) {
    return axios.delete(`${this.conversationUrl(conversationId)}/${id}`);
  }
}

export default new ColleagueInvitationsAPI();
