/* global axios */
import ApiClient from './ApiClient';

// "Relatórios › Meta": official WhatsApp inboxes' messages by how they went out
class MetaReportsAPI extends ApiClient {
  constructor() {
    super('meta_report', { accountScoped: true });
  }

  getReport({ since, until, inboxId }) {
    return axios.get(this.url, {
      params: { since, until, inbox_id: inboxId || undefined },
    });
  }
}

export default new MetaReportsAPI();
