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

  // Models the service offers to a saved credential
  models(id) {
    return axios.get(`${this.url}/${id}/models`);
  }

  // Models for a key being typed; on edit (id), a blank key uses the saved one
  previewModels({ id, provider, apiKey, baseUrl }) {
    return axios.post(`${this.url}/preview_models`, {
      id,
      credential: { provider, api_key: apiKey, base_url: baseUrl },
    });
  }
}

export default new CredentialsAPI();
