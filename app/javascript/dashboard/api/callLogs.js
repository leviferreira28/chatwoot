/* global axios */
import ApiClient from './ApiClient';

class CallLogsAPI extends ApiClient {
  constructor() {
    super('call_logs', { accountScoped: true });
  }

  log({ phone, direction, status, durationSeconds }) {
    return axios.post(this.url, {
      phone,
      direction,
      status,
      duration_seconds: durationSeconds,
    });
  }
}

export default new CallLogsAPI();
