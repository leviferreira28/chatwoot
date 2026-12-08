/* global axios */
import ApiClient from './ApiClient';

class SipCredentialAPI extends ApiClient {
  constructor() {
    super('sip_credential', { accountScoped: true });
  }

  show() {
    return axios.get(this.url);
  }

  save({ sipUsername, sipPassword }) {
    return axios.put(this.url, {
      sip_credential: { sip_username: sipUsername, sip_password: sipPassword },
    });
  }

  remove() {
    return axios.delete(this.url);
  }
}

export default new SipCredentialAPI();
