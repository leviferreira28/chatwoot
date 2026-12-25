/* global axios */
import ApiClient from './ApiClient';

// "Relatórios › Auditoria": monthly quality audit of the attendances
class QualityAuditAPI extends ApiClient {
  constructor() {
    super('quality_audit', { accountScoped: true });
  }

  getSetting() {
    return axios.get(`${this.url}/setting`);
  }

  updateSetting(setting) {
    return axios.patch(`${this.url}/setting`, setting);
  }

  getRuns() {
    return axios.get(`${this.url}/runs`);
  }

  getRun(id) {
    return axios.get(`${this.url}/runs/${id}`);
  }

  startRun(month) {
    return axios.post(`${this.url}/runs`, { month });
  }

  // A signed link to the month's .zip of PDFs
  getReport(id) {
    return axios.get(`${this.url}/runs/${id}/report`);
  }

  getItem(id) {
    return axios.get(`${this.url}/items/${id}`);
  }
}

export default new QualityAuditAPI();
