/* global axios */
import ApiClient from './ApiClient';

// "Motivos de atendimento": the reasons the AI agents pick when they transfer or close
class ServiceReasonsAPI extends ApiClient {
  constructor() {
    super('service_reasons', { accountScoped: true });
  }

  importTemplate() {
    return axios.post(`${this.url}/import_template`);
  }
}

export default new ServiceReasonsAPI();
