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
}

export default new TranscriptionSettingAPI();
