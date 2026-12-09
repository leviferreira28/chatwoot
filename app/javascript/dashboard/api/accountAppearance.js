/* global axios */
import ApiClient from './ApiClient';

class AccountAppearanceAPI extends ApiClient {
  constructor() {
    super('appearance', { accountScoped: true });
  }

  show() {
    return axios.get(this.url);
  }

  // Sent as multipart so the logo, dark logo and favicon files go with the colors
  save(formData) {
    return axios.patch(this.url, formData);
  }
}

export default new AccountAppearanceAPI();
