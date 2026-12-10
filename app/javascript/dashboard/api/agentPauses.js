/* global axios */
import ApiClient from './ApiClient';

class AgentPausesAPI extends ApiClient {
  constructor() {
    super('agent_pauses', { accountScoped: true });
  }

  getCurrent() {
    return axios.get(`${this.url}/current`);
  }

  getActive() {
    return axios.get(`${this.url}/active`);
  }

  getReport({ since, until, userId, pauseReasonId }) {
    return axios.get(this.url, {
      params: {
        since,
        until,
        user_id: userId || undefined,
        pause_reason_id: pauseReasonId || undefined,
      },
    });
  }

  start(pauseReasonId, teamIds = []) {
    return axios.post(this.url, {
      pause_reason_id: pauseReasonId,
      team_ids: teamIds,
    });
  }

  finish(id) {
    return axios.post(`${this.url}/${id}/finish`);
  }
}

export default new AgentPausesAPI();
