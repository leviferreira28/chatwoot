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

  // Without a pause reason, otherReason is the agent's own text ("Outro")
  start(pauseReasonId, teamIds = [], otherReason = null) {
    return axios.post(this.url, {
      pause_reason_id: pauseReasonId,
      other_reason: otherReason,
      team_ids: teamIds,
    });
  }

  finish(id) {
    return axios.post(`${this.url}/${id}/finish`);
  }
}

export default new AgentPausesAPI();
