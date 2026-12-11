import ApiClient from './ApiClient';

class WhatsappConnectionsAPI extends ApiClient {
  constructor() {
    super('whatsapp_connections', { accountScoped: true });
  }
}

export default new WhatsappConnectionsAPI();
