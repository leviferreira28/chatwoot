/* global axios */
import ApiClient from './ApiClient';

class HubsoftSettingAPI extends ApiClient {
  constructor() {
    super('hubsoft_setting', { accountScoped: true });
  }

  show() {
    return axios.get(this.url);
  }

  save(setting) {
    return axios.patch(this.url, { hubsoft_setting: setting });
  }

  test() {
    return axios.post(`${this.url}/test`);
  }
}

export default new HubsoftSettingAPI();
