/* global axios */
import ApiClient from './ApiClient';

// "Rede" tab of the HubSoft panel: connection actions and the PPPoE login
class HubsoftNetworkAPI extends ApiClient {
  constructor() {
    super('hubsoft_network', { accountScoped: true });
  }

  run({ conversationId, serviceId, action }) {
    return axios.post(`${this.url}/run`, {
      conversation_id: conversationId,
      service_id: serviceId,
      network_action: action,
    });
  }

  pppoe({ conversationId, serviceId }) {
    return axios.post(`${this.url}/pppoe`, {
      conversation_id: conversationId,
      service_id: serviceId,
    });
  }
}

export default new HubsoftNetworkAPI();
