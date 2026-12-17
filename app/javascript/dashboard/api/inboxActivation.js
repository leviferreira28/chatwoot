/* global axios */
import ApiClient from './ApiClient';

// Inactivate or reactivate an inbox (administrators)
class InboxActivationAPI extends ApiClient {
  constructor() {
    super('inboxes', { accountScoped: true });
  }

  update(inboxId, active) {
    return axios.patch(`${this.url}/${inboxId}/activation`, { active });
  }
}

export default new InboxActivationAPI();
