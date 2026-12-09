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
}

export default new CopilotSettingAPI();
