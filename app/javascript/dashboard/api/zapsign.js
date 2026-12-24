/* global axios */
import ApiClient from './ApiClient';

// "Contratos" (ZapSign): models, a model's fields filled for the conversation, the contact's
// contracts, sending a new one and canceling one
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

  // A contract already filled in (PDF generated in HubSoft)
  sendPdf({ conversationId, file, name, signerName }) {
    const form = new FormData();
    form.append('conversation_id', conversationId);
    form.append('file', file);
    form.append('template_name', name);
    form.append('signer_name', signerName);
    return axios.post(this.url, form);
  }

  cancel(id, { reason, notifyCustomer }) {
    return axios.post(`${this.url}/${id}/cancel`, {
      reason,
      notify_customer: notifyCustomer,
    });
  }
}

export default new ZapsignAPI();
