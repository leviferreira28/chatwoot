/* global axios */
import ApiClient from './ApiClient';

// Integração › KzSign: the A1 certificate, timestamp server and link validity
class KzSignatureSettingAPI extends ApiClient {
  constructor() {
    super('kz_signature_setting', { accountScoped: true });
  }

  show() {
    return axios.get(this.url);
  }

  // { certificate (File), password, tsa_url, link_days, enabled, pdf_options, AI credential and model }
  save({
    certificate,
    password,
    tsaUrl,
    linkDays,
    enabled,
    pdfOptions,
    aiCredentialId,
    aiModel,
  }) {
    const form = new FormData();
    if (certificate) {
      form.append('certificate', certificate);
      form.append('password', password || '');
    }
    if (tsaUrl !== undefined) form.append('tsa_url', tsaUrl);
    if (linkDays !== undefined) form.append('link_days', linkDays);
    if (enabled !== undefined) form.append('enabled', enabled);
    if (pdfOptions) form.append('pdf_options', JSON.stringify(pdfOptions));
    if (aiCredentialId !== undefined)
      form.append('ai_credential_id', aiCredentialId);
    if (aiModel !== undefined) form.append('ai_model', aiModel);
    return axios.patch(this.url, form);
  }

  // Integração › remove: erases what was saved
  remove() {
    return axios.delete(this.url);
  }
}

export default new KzSignatureSettingAPI();
