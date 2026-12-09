import { frontendURL } from '../../../../helper/URLHelper';
import SettingsWrapper from '../SettingsWrapper.vue';
import Index from './Index.vue';
import PhoneIntegration from './PhoneIntegration.vue';

export default {
  routes: [
    {
      path: frontendURL('accounts/:accountId/settings/integration'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'settings_integration_hub',
          meta: {
            permissions: ['administrator'],
          },
          component: Index,
        },
        {
          path: 'phone',
          name: 'settings_integration_phone',
          meta: {
            permissions: ['administrator'],
          },
          component: PhoneIntegration,
        },
      ],
    },
  ],
};
