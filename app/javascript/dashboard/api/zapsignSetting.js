/* global axios */
import ApiClient from './ApiClient';

// Integração › ZapSign: the account's key, its environment and the contract models
class ZapsignSettingAPI extends ApiClient {
  constructor() {
    super('zapsign_setting', { accountScoped: true });
  }

  show() {
    return axios.get(this.url);
  }

  save(payload) {
    return axios.patch(this.url, payload);
  }

  test() {
    return axios.post(`${this.url}/test`);
  }
}

export default new ZapsignSettingAPI();
