/* global axios */
import ApiClient from './ApiClient';

class SmtpSettingAPI extends ApiClient {
  constructor() {
    super('smtp_setting', { accountScoped: false });
  }

  show() {
    return axios.get(this.url);
  }

  save(smtpSetting) {
    return axios.patch(this.url, { smtp_setting: smtpSetting });
  }

  sendTest() {
    return axios.post(`${this.url}/test`);
  }
}

export default new SmtpSettingAPI();
