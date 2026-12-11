/* global axios */
import ApiClient from './ApiClient';

// Unofficial WhatsApp inboxes (QR code sessions) and the hybrid mode of official ones
class WhatsappQrAPI extends ApiClient {
  constructor() {
    super('', { accountScoped: true });
  }

  inboxUrl(inboxId) {
    return `${this.url}inboxes/${inboxId}`;
  }

  createInbox({ name, provider }) {
    return axios.post(`${this.url}whatsapp_qr_inboxes`, { name, provider });
  }

  connection(inboxId) {
    return axios.get(`${this.inboxUrl(inboxId)}/whatsapp_qr_connection`);
  }

  connect(inboxId) {
    return axios.post(
      `${this.inboxUrl(inboxId)}/whatsapp_qr_connection/connect`
    );
  }

  pairingCode(inboxId, phone) {
    return axios.post(
      `${this.inboxUrl(inboxId)}/whatsapp_qr_connection/pairing_code`,
      { phone }
    );
  }

  logout(inboxId) {
    return axios.delete(
      `${this.inboxUrl(inboxId)}/whatsapp_qr_connection/logout`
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

export default new WhatsappQrAPI();
