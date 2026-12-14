/* global axios */
import ApiClient from './ApiClient';

// Live monitor: the picture of the supervised teams and the supervisor's actions
class LiveMonitorAPI extends ApiClient {
  constructor() {
    super('live_monitor', { accountScoped: true });
  }

  overview(timezone) {
    return axios.get(this.url, { params: { timezone } });
  }

  messages(conversationId) {
    return axios.get(`${this.url}/messages`, {
      params: { conversation_id: conversationId },
    });
  }

  endPause(agentId) {
    return axios.post(`${this.url}/end_pause`, { agent_id: agentId });
  }

  // target: agent | team | queue
  transfer({ conversationIds, target, agentId = null, teamId = null }) {
    return axios.post(`${this.url}/transfer`, {
      conversation_ids: conversationIds,
      target,
      agent_id: agentId,
      team_id: teamId,
    });
  }

  distribute(teamId) {
    return axios.post(`${this.url}/distribute`, { team_id: teamId });
  }
}

export default new LiveMonitorAPI();
