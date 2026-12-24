/* global axios */
import ApiClient from './ApiClient';

// Integração › KzSign: the A1 certificate, timestamp server and link validity
class KzSignatureSettingAPI extends ApiClient {
  constructor() {
    super('kz_signature_setting', { accountScoped: true });
  }

  show() {
    return axios.get(this.url);
  }

  // { certificate (File), password, tsa_url, link_days, enabled }
  save({ certificate, password, tsaUrl, linkDays, enabled }) {
    const form = new FormData();
    if (certificate) {
      form.append('certificate', certificate);
      form.append('password', password || '');
    }
    if (tsaUrl !== undefined) form.append('tsa_url', tsaUrl);
    if (linkDays !== undefined) form.append('link_days', linkDays);
    if (enabled !== undefined) form.append('enabled', enabled);
    return axios.patch(this.url, form);
  }

  // Integração › remove: erases what was saved
  remove() {
    return axios.delete(this.url);
  }
}

export default new KzSignatureSettingAPI();
