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

  // The template filled with the company's data: { prompt, internal_base, tools, ... }
  renderTemplate(key, values) {
    return axios.post(`${this.url}/render_template`, { key, values });
  }

  // The template with the company's data, merged section by section with the agent's texts
  templateMerge(payload) {
    return axios.post(`${this.url}/template_merge`, payload);
  }

  // "Uso do modelo reserva": { agents, items, groups } of the period (today, 7, 30)
  modelUsage(period, agent) {
    return axios.get(`${this.url}/model_usage`, { params: { period, agent } });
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
