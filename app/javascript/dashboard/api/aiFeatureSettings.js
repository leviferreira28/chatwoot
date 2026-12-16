/* global axios */
import ApiClient from './ApiClient';

// "IA": which credential and model each AI feature uses (updated by feature name)
class AiFeatureSettingsAPI extends ApiClient {
  constructor() {
    super('ai_feature_settings', { accountScoped: true });
  }

  // The assistant's picture (the mascot); without a file, removes it
  uploadAvatar(feature, file) {
    const data = new FormData();
    if (file) data.append('avatar', file);
    else data.append('remove_avatar', 'true');
    return axios.post(`${this.url}/${feature}/avatar`, data);
  }
}

export default new AiFeatureSettingsAPI();
