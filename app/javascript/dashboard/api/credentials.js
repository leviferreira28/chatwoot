/* global axios */
import ApiClient from './ApiClient';

// "Credenciais": the account's API keys and the global ones shared with it
class CredentialsAPI extends ApiClient {
  constructor() {
    super('credentials', { accountScoped: true });
  }

  test(id) {
    return axios.post(`${this.url}/${id}/test`);
  }
}

export default new CredentialsAPI();
