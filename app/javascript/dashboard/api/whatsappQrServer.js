/* global axios */
import ApiClient from './ApiClient';

// Servers of the unofficial WhatsApp engines (super admins)
class WhatsappQrServerAPI extends ApiClient {
  constructor() {
    super('whatsapp_qr_servers', { accountScoped: false });
  }

  save(provider, server) {
    return axios.patch(`${this.url}/${provider}`, {
      whatsapp_qr_server: server,
    });
  }

  test(provider) {
    return axios.post(`${this.url}/${provider}/test`);
  }
}

export default new WhatsappQrServerAPI();
