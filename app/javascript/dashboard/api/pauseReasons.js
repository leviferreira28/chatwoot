import ApiClient from './ApiClient';

class PauseReasonsAPI extends ApiClient {
  constructor() {
    super('pause_reasons', { accountScoped: true });
  }
}

export default new PauseReasonsAPI();
