/* global axios */
import ApiClient from './ApiClient';

class TranscriptionSettingAPI extends ApiClient {
  constructor() {
    super('transcription_setting', { accountScoped: true });
  }

  show() {
    return axios.get(this.url);
  }

  save(transcriptionSetting) {
    return axios.patch(this.url, {
      transcription_setting: transcriptionSetting,
    });
  }

  // Integração › remove: erases what was saved
  remove() {
    return axios.delete(this.url);
  }
}

export default new TranscriptionSettingAPI();
