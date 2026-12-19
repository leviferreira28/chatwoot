import { frontendURL } from '../../../../helper/URLHelper';
import SettingsWrapper from '../SettingsWrapper.vue';
import Index from './Index.vue';

// "Agentes" of AI: administrators only
export default {
  routes: [
    {
      path: frontendURL('accounts/:accountId/settings/agentes'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'ai_agents_index',
          component: Index,
          meta: { permissions: ['administrator'] },
        },
      ],
    },
  ],
};
