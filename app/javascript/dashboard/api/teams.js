/* global axios */
// import ApiClient from './ApiClient';
import CacheEnabledApiClient from './CacheEnabledApiClient';

export class TeamsAPI extends CacheEnabledApiClient {
  constructor() {
    super('teams', { accountScoped: true });
  }

  // eslint-disable-next-line class-methods-use-this
  get cacheModelName() {
    return 'team';
  }

  // eslint-disable-next-line class-methods-use-this
  extractDataFromResponse(response) {
    return response.data;
  }

  // eslint-disable-next-line class-methods-use-this
  marshallData(dataToParse) {
    return { data: dataToParse };
  }

  getAgents({ teamId }) {
    return axios.get(`${this.url}/${teamId}/team_members`);
  }

  addAgents({ teamId, agentsList }) {
    return axios.post(`${this.url}/${teamId}/team_members`, {
      user_ids: agentsList,
    });
  }

  // members: optional per-agent distribution settings
  // [{ user_id, receives_auto_assignment, distribution_weight, assignment_limit, supervisor }]
  updateAgents({ teamId, agentsList, members }) {
    return axios.patch(`${this.url}/${teamId}/team_members`, {
      user_ids: agentsList,
      ...(members ? { members } : {}),
    });
  }
}

export default new TeamsAPI();
