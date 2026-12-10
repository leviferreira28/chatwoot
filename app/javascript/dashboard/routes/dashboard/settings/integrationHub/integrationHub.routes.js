import { frontendURL } from '../../../../helper/URLHelper';
import SettingsWrapper from '../SettingsWrapper.vue';
import Index from './Index.vue';
import PhoneIntegration from './PhoneIntegration.vue';
import EmailIntegration from './EmailIntegration.vue';
import BackupIntegration from './BackupIntegration.vue';
import HubsoftIntegration from './HubsoftIntegration.vue';
import CopilotIntegration from './CopilotIntegration.vue';
import EvolutionGoIntegration from './EvolutionGoIntegration.vue';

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
        {
          path: 'hubsoft',
          name: 'settings_integration_hubsoft',
          meta: {
            permissions: ['administrator'],
          },
          component: HubsoftIntegration,
        },
        {
          path: 'copilot',
          name: 'settings_integration_copilot',
          meta: {
            permissions: ['administrator'],
          },
          component: CopilotIntegration,
        },
        {
          path: 'email',
          name: 'settings_integration_email',
          meta: {
            permissions: ['administrator'],
          },
          component: EmailIntegration,
        },
        {
          path: 'evolution-go',
          name: 'settings_integration_evolution_go',
          meta: {
            permissions: ['administrator'],
          },
          component: EvolutionGoIntegration,
        },
        {
          path: 'backup',
          name: 'settings_integration_backup',
          meta: {
            permissions: ['administrator'],
          },
          component: BackupIntegration,
        },
      ],
    },
  ],
};
