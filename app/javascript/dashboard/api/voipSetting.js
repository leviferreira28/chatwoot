/* global axios */
import ApiClient from './ApiClient';

class VoipSettingAPI extends ApiClient {
  constructor() {
    super('voip_setting', { accountScoped: true });
  }

  show() {
    return axios.get(this.url);
  }

  save(voipSetting) {
    return axios.patch(this.url, { voip_setting: voipSetting });
  }

  regenerateWebhookToken() {
    return axios.post(`${this.url}/regenerate_webhook_token`);
  }

  // Integração › remove: erases what was saved
  remove() {
    return axios.delete(this.url);
  }
}

export default new VoipSettingAPI();
