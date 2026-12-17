import ApiClient from './ApiClient';

// WhatsApp QR sessions that dropped by themselves (red banner on top of the dashboard)
class WhatsappQrAlertsAPI extends ApiClient {
  constructor() {
    super('whatsapp_qr_alerts', { accountScoped: true });
  }
}

export default new WhatsappQrAlertsAPI();
