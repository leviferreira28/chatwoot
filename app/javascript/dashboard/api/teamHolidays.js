import ApiClient from './ApiClient';

class TeamHolidaysAPI extends ApiClient {
  constructor() {
    super('team_holidays', { accountScoped: true });
  }
}

export default new TeamHolidaysAPI();
