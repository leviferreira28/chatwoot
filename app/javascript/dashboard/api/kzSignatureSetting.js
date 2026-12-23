/* global axios */
import ApiClient from './ApiClient';

// Integração › Assinatura KzChat: the A1 certificate, timestamp server and link validity
class KzSignatureSettingAPI extends ApiClient {
  constructor() {
    super('kz_signature_setting', { accountScoped: true });
  }

  show() {
    return axios.get(this.url);
  }

  // { certificate (File), password, tsa_url, link_days }
  save({ certificate, password, tsaUrl, linkDays }) {
    const form = new FormData();
    if (certificate) {
      form.append('certificate', certificate);
      form.append('password', password || '');
    }
    if (tsaUrl !== undefined) form.append('tsa_url', tsaUrl);
    if (linkDays !== undefined) form.append('link_days', linkDays);
    return axios.patch(this.url, form);
  }
}

export default new KzSignatureSettingAPI();
