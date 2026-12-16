import { frontendURL } from '../../../../helper/URLHelper';
import SettingsWrapper from '../SettingsWrapper.vue';
import CredentialsIndex from './Index.vue';
import AiFeaturesIndex from './AiFeatures.vue';

// "Credenciais" and "IA": administrators only
export default {
  routes: [
    {
      path: frontendURL('accounts/:accountId/settings/credenciais'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'credentials_index',
          component: CredentialsIndex,
          meta: { permissions: ['administrator'] },
        },
      ],
    },
    {
      path: frontendURL('accounts/:accountId/settings/ia'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'ai_features_index',
          component: AiFeaturesIndex,
          meta: { permissions: ['administrator'] },
        },
      ],
    },
  ],
};
