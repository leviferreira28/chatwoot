/* global axios */
import ApiClient from './ApiClient';

// Unofficial WhatsApp inboxes (Evolution Go sessions) and the hybrid mode of official ones
class EvolutionGoAPI extends ApiClient {
  constructor() {
    super('', { accountScoped: true });
  }

  inboxUrl(inboxId) {
    return `${this.url}inboxes/${inboxId}`;
  }

  createInbox(name) {
    return axios.post(`${this.url}evolution_go_inboxes`, { name });
  }

  connection(inboxId) {
    return axios.get(`${this.inboxUrl(inboxId)}/evolution_go_connection`);
  }

  connect(inboxId) {
    return axios.post(
      `${this.inboxUrl(inboxId)}/evolution_go_connection/connect`
    );
  }

  logout(inboxId) {
    return axios.delete(
      `${this.inboxUrl(inboxId)}/evolution_go_connection/logout`
    );
  }

  hybridMode(inboxId) {
    return axios.get(`${this.inboxUrl(inboxId)}/hybrid_mode`);
  }

  updateHybridMode(inboxId, transportInboxId) {
    return axios.patch(`${this.inboxUrl(inboxId)}/hybrid_mode`, {
      transport_inbox_id: transportInboxId,
    });
  }
}

export default new EvolutionGoAPI();
