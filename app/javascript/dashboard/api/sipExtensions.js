import ApiClient from './ApiClient';

class SipExtensionsAPI extends ApiClient {
  constructor() {
    super('sip_extensions', { accountScoped: true });
  }
}

export default new SipExtensionsAPI();
