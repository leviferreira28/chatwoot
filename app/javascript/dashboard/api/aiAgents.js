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

  // A short message to one model: { ok } or { ok: false, error }
  testModel({ credential_id: credentialId, model, reasoning_effort: effort }) {
    return axios.post(`${this.url}/test_model`, {
      credential_id: credentialId,
      model,
      reasoning_effort: effort,
    });
  }

  // The photo on the agent's messages
  uploadAvatar(id, file) {
    const data = new FormData();
    data.append('avatar', file);
    return axios.post(`${this.url}/${id}/avatar`, data);
  }

  removeAvatar(id) {
    return axios.delete(`${this.url}/${id}/avatar`);
  }

  saveChannels(channels) {
    return axios.patch(`${this.url}/channels`, { channels });
  }
}

export default new AiAgentsAPI();
