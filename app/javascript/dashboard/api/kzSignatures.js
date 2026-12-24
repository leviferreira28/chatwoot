/* global axios */
import ApiClient from './ApiClient';

// "Contratos" with the KzSign: models, a model's fields filled for the
// conversation, the contact's contracts, sending a new one (with what the customer goes
// through for that send) and canceling one
class KzSignaturesAPI extends ApiClient {
  constructor() {
    super('kz_signatures', { accountScoped: true });
  }

  status() {
    return axios.get(`${this.url}/status`);
  }

  templates() {
    return axios.get(`${this.url}/templates`);
  }

  template(id, conversationId) {
    return axios.get(`${this.url}/templates/${id}`, {
      params: { conversation_id: conversationId },
    });
  }

  documents(conversationId) {
    return axios.get(this.url, { params: { conversation_id: conversationId } });
  }

  send(payload) {
    return axios.post(this.url, payload);
  }

  sendPdf({ conversationId, file, name, signerName, options }) {
    const form = new FormData();
    form.append('conversation_id', conversationId);
    form.append('file', file);
    form.append('template_name', name);
    form.append('signer_name', signerName);
    form.append('options', JSON.stringify(options));
    return axios.post(this.url, form);
  }

  cancel(id, { reason, notifyCustomer }) {
    return axios.post(`${this.url}/${id}/cancel`, {
      reason,
      notify_customer: notifyCustomer,
    });
  }
}

export default new KzSignaturesAPI();
