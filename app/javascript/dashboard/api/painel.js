/* global axios */
import ApiClient from './ApiClient';

// Numbers for the home page and the dashboard (Painel)
class PainelAPI extends ApiClient {
  constructor() {
    super('painel', { accountScoped: true });
  }

  get({ since, until, timezone }) {
    return axios.get(this.url, { params: { since, until, timezone } });
  }

  home(timezone) {
    return axios.get(`${this.url}/home`, { params: { timezone } });
  }
}

export default new PainelAPI();
