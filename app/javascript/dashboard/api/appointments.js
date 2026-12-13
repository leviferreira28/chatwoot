/* global axios */
import ApiClient from './ApiClient';

// "Agendamentos": returns and future services scheduled for contacts
class AppointmentsAPI extends ApiClient {
  constructor() {
    super('appointments', { accountScoped: true });
  }

  list(params = {}) {
    return axios.get(this.url, { params });
  }

  done(id) {
    return axios.post(`${this.url}/${id}/done`);
  }

  remindAgain(id) {
    return axios.post(`${this.url}/${id}/remind_again`);
  }
}

export default new AppointmentsAPI();
