/* global axios */
import ApiClient from './ApiClient';

class HubsoftAPI extends ApiClient {
  constructor() {
    super('hubsoft', { accountScoped: true });
  }

  customers({ conversationId, busca, termo }) {
    return axios.get(`${this.url}/customers`, {
      params: { conversation_id: conversationId, busca, termo },
    });
  }

  invoices(serviceId) {
    return axios.get(`${this.url}/invoices`, {
      params: { service_id: serviceId },
    });
  }

  trustUnlock({ serviceId, days, conversationId }) {
    return axios.post(`${this.url}/trust_unlock`, {
      service_id: serviceId,
      days,
      conversation_id: conversationId,
    });
  }
}

export default new HubsoftAPI();
