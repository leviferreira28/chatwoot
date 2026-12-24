/* global axios */
import ApiClient from './ApiClient';

class CopilotSettingAPI extends ApiClient {
  constructor() {
    super('copilot_setting', { accountScoped: true });
  }

  show() {
    return axios.get(this.url);
  }

  save(copilotSetting) {
    return axios.patch(this.url, { copilot_setting: copilotSetting });
  }

  // Integração › remove: erases what was saved
  remove() {
    return axios.delete(this.url);
  }
}

export default new CopilotSettingAPI();
