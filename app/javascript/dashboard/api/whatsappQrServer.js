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

  // Back to the stack's own service
  remove(provider) {
    return axios.delete(`${this.url}/${provider}`);
  }

  test(provider) {
    return axios.post(`${this.url}/${provider}/test`);
  }

  license(provider) {
    return axios.get(`${this.url}/${provider}/license`);
  }

  registerLicense(provider, accountId) {
    return axios.post(`${this.url}/${provider}/license_register`, {
      account_id: accountId,
    });
  }
}

export default new WhatsappQrServerAPI();
