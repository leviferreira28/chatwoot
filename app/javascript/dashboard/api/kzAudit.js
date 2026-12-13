/* global axios */
import ApiClient from './ApiClient';

// "Auditoria": changes to records (audit_entries) and sign-in attempts (access_logs)
class KzAuditAPI extends ApiClient {
  constructor() {
    super('audit_entries', { accountScoped: true });
  }

  getChanges(params) {
    return axios.get(this.url, { params });
  }

  getAccess(params) {
    return axios.get(this.url.replace('audit_entries', 'access_logs'), {
      params,
    });
  }
}

export default new KzAuditAPI();
