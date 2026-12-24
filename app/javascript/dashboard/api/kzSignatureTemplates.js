/* global axios */
import ApiClient from './ApiClient';

// The contract models of the KzSign (.docx with {{variables}})
class KzSignatureTemplatesAPI extends ApiClient {
  constructor() {
    super('kz_signature_templates', { accountScoped: true });
  }

  static form({ name, file, fixedValues, options, active, aiGroup }) {
    const form = new FormData();
    if (name !== undefined) form.append('name', name);
    if (file) form.append('file', file);
    if (fixedValues) form.append('fixed_values', JSON.stringify(fixedValues));
    if (options) form.append('options', JSON.stringify(options));
    if (active !== undefined) form.append('active', active);
    if (aiGroup !== undefined) form.append('ai_group', aiGroup);
    return form;
  }

  createTemplate(values) {
    return axios.post(this.url, KzSignatureTemplatesAPI.form(values));
  }

  updateTemplate(id, values) {
    return axios.patch(
      `${this.url}/${id}`,
      KzSignatureTemplatesAPI.form(values)
    );
  }
}

export default new KzSignatureTemplatesAPI();
