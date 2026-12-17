/* global axios */
import ApiClient from './ApiClient';

// Settings › Modelos: templates created in KzChat, sent to Meta for approval
class TemplateSubmissionsAPI extends ApiClient {
  constructor() {
    super('template_submissions', { accountScoped: true });
  }

  // With a media header the example file goes along, so the form travels as JSON text
  submit({ inboxId, form, headerFile }) {
    if (!headerFile) {
      return axios.post(this.url, { inbox_id: inboxId, form });
    }
    const data = new FormData();
    data.append('inbox_id', inboxId);
    data.append('form', JSON.stringify(form));
    data.append('header_file', headerFile);
    return axios.post(this.url, data);
  }

  draft({ description, draft, rejectedReason }) {
    return axios.post(`${this.url}/draft`, {
      description,
      draft,
      rejected_reason: rejectedReason,
    });
  }

  remove({ inboxId, name }) {
    return axios.post(`${this.url}/remove`, { inbox_id: inboxId, name });
  }
}

export default new TemplateSubmissionsAPI();
