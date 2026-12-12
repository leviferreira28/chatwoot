/* global axios */
import ApiClient from './ApiClient';

class TeamHolidaysAPI extends ApiClient {
  constructor() {
    super('team_holidays', { accountScoped: true });
  }

  // Automatic national holidays on or off
  setNational(enabled) {
    return axios.patch(`${this.url}/national`, { enabled });
  }

  cities(state) {
    return axios.get(`${this.url}/cities`, { params: { state } });
  }
}

export default new TeamHolidaysAPI();
