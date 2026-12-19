/* global axios */
import ApiClient from './ApiClient';

// "Agentes": the AI agents, the channels they answer and the preview of their prompt
class AiAgentsAPI extends ApiClient {
  constructor() {
    super('ai_agents', { accountScoped: true });
  }

  templates() {
    return axios.get(`${this.url}/templates`);
  }

  preview(agent, id) {
    return axios.post(`${this.url}/preview`, { id, ai_agent: agent });
  }

  saveChannels(channels) {
    return axios.patch(`${this.url}/channels`, { channels });
  }
}

export default new AiAgentsAPI();
