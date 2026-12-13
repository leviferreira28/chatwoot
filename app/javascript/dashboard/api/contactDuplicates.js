/* global axios */
import ApiClient from './ApiClient';

// "Possíveis duplicados" (administrators)
class ContactDuplicatesAPI extends ApiClient {
  constructor() {
    super('contact_duplicates', { accountScoped: true });
  }

  mergeNinthDigit() {
    return axios.post(`${this.url}/merge_ninth_digit`);
  }
}

export default new ContactDuplicatesAPI();
