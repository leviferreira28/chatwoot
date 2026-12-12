/* global axios */
import ApiClient from './ApiClient';

// One message to many conversations in progress (Api::V1::Accounts::BulkMessagesController)
class BulkMessagesAPI extends ApiClient {
  constructor() {
    super('bulk_messages', { accountScoped: true });
  }

  preview(filters) {
    return axios.post(`${this.url}/preview`, { filters });
  }

  send(filters, content) {
    return axios.post(this.url, { filters, content });
  }
}

export default new BulkMessagesAPI();
