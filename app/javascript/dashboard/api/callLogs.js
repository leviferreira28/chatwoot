/* global axios */
import ApiClient from './ApiClient';

class CallLogsAPI extends ApiClient {
  constructor() {
    super('call_logs', { accountScoped: true });
  }

  log({
    phone,
    direction,
    status,
    durationSeconds,
    startedAt,
    conversationId,
  }) {
    return axios.post(this.url, {
      phone,
      direction,
      status,
      duration_seconds: durationSeconds,
      started_at: startedAt,
      conversation_id: conversationId || undefined,
    });
  }

  recent() {
    return axios.get(`${this.url}/recent`);
  }

  getReport({ since, until, userId, direction, status }) {
    return axios.get(this.url, {
      params: {
        since,
        until,
        user_id: userId || undefined,
        direction: direction || undefined,
        status: status || undefined,
      },
    });
  }
}

export default new CallLogsAPI();
