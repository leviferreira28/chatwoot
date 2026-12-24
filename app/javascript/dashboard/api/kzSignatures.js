/* global axios */
import ApiClient from './ApiClient';

// "Contratos" with the KzSign: the contact's contracts, sending a new one (the contract
// attached, PDF or Word) and canceling one
class KzSignaturesAPI extends ApiClient {
  constructor() {
    super('kz_signatures', { accountScoped: true });
  }

  status() {
    return axios.get(`${this.url}/status`);
  }

  documents(conversationId) {
    return axios.get(this.url, { params: { conversation_id: conversationId } });
  }

  sendPdf({ conversationId, file, name, signerName }) {
    const form = new FormData();
    form.append('conversation_id', conversationId);
    form.append('file', file);
    form.append('template_name', name);
    form.append('signer_name', signerName);
    return axios.post(this.url, form);
  }

  // The client's name written in a PDF about to be sent ({ name }, empty when it has none)
  pdfSigner(file) {
    const form = new FormData();
    form.append('file', file);
    return axios.post(`${this.url}/pdf_signer`, form);
  }

  // The team approves the identity the AI did not confirm
  approveIdentity(id) {
    return axios.post(`${this.url}/${id}/approve_identity`);
  }

  cancel(id, { reason, notifyCustomer }) {
    return axios.post(`${this.url}/${id}/cancel`, {
      reason,
      notify_customer: notifyCustomer,
    });
  }
}

export default new KzSignaturesAPI();
