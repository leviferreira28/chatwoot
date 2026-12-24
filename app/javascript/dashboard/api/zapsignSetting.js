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

  // Integração › remove: erases what was saved
  remove() {
    return axios.delete(this.url);
  }
}

export default new ZapsignSettingAPI();
