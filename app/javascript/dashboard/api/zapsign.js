/* global axios */
import ApiClient from './ApiClient';

// "Contratos" (ZapSign): models, a model's fields filled for the conversation, the contact's
// contracts and sending a new one
class ZapsignAPI extends ApiClient {
  constructor() {
    super('zapsign', { accountScoped: true });
  }

  status() {
    return axios.get(`${this.url}/status`);
  }

  templates() {
    return axios.get(`${this.url}/templates`);
  }

  template(token, conversationId) {
    return axios.get(`${this.url}/templates/${token}`, {
      params: { conversation_id: conversationId },
    });
  }

  documents(conversationId) {
    return axios.get(`${this.url}/documents`, {
      params: { conversation_id: conversationId },
    });
  }

  send(payload) {
    return axios.post(this.url, payload);
  }
}

export default new ZapsignAPI();
