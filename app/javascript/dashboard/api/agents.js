/* global axios */

import ApiClient from './ApiClient';

class Agents extends ApiClient {
  constructor() {
    super('agents', { accountScoped: true });
  }

  // Profile photo of an agent, set by an administrator
  updateAvatar(agentId, file) {
    const formData = new FormData();
    formData.append('avatar', file);
    return axios.put(`${this.url}/${agentId}/avatar`, formData);
  }

  deleteAvatar(agentId) {
    return axios.delete(`${this.url}/${agentId}/avatar`);
  }

  bulkInvite({ emails }) {
    return axios.post(`${this.url}/bulk_create`, {
      emails,
    });
  }
}

export default new Agents();
