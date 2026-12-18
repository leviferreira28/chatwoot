/* global axios */
import ApiClient from './ApiClient';

// "Ferramentas": the AI agents' tools, their settings, a test bench and the call log
class AgentToolsAPI extends ApiClient {
  constructor() {
    super('agent_tools', { accountScoped: true });
  }

  saveSettings(payload) {
    return axios.patch(`${this.url}/settings`, payload);
  }

  run(payload) {
    return axios.post(`${this.url}/run`, payload);
  }

  runs(params = {}) {
    return axios.get(`${this.url}/runs`, { params });
  }
}

export default new AgentToolsAPI();
