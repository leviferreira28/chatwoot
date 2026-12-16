import ApiClient from './ApiClient';

// "IA": which credential and model each AI feature uses (updated by feature name)
class AiFeatureSettingsAPI extends ApiClient {
  constructor() {
    super('ai_feature_settings', { accountScoped: true });
  }
}

export default new AiFeatureSettingsAPI();
