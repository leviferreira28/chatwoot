/* global axios */
import ApiClient from './ApiClient';

// Speech for a short text in the ElevenLabs voice the Super Admin chose
class VoiceAPI extends ApiClient {
  constructor() {
    super('voice', { accountScoped: true });
  }

  speak(text) {
    return axios.post(this.url, { text }, { responseType: 'blob' });
  }
}

export default new VoiceAPI();
