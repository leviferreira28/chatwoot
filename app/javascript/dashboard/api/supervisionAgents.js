/* global axios */
import ApiClient from './ApiClient';

class SupervisionAgentsAPI extends ApiClient {
  constructor() {
    super('supervision_agents', { accountScoped: true });
  }

  today(timezone) {
    return axios.get(this.url, { params: { timezone } });
  }
}

export default new SupervisionAgentsAPI();
