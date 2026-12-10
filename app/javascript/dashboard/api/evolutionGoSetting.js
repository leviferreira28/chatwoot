/* global axios */
import ApiClient from './ApiClient';

class EvolutionGoSettingAPI extends ApiClient {
  constructor() {
    super('evolution_go_setting', { accountScoped: false });
  }

  show() {
    return axios.get(this.url);
  }

  save(evolutionGoSetting) {
    return axios.patch(this.url, { evolution_go_setting: evolutionGoSetting });
  }

  test() {
    return axios.post(`${this.url}/test`);
  }
}

export default new EvolutionGoSettingAPI();
