/* global axios */
import ApiClient from './ApiClient';

// The Super Admin leaves the account they entered as support
class SupportAccessAPI extends ApiClient {
  constructor() {
    super('support_access', { accountScoped: true });
  }

  leave() {
    return axios.delete(this.url);
  }
}

export default new SupportAccessAPI();
