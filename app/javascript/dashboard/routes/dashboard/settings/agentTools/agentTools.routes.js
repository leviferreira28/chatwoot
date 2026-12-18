import { frontendURL } from '../../../../helper/URLHelper';
import SettingsWrapper from '../SettingsWrapper.vue';
import Index from './Index.vue';

// "Ferramentas" of the AI agents: administrators only
export default {
  routes: [
    {
      path: frontendURL('accounts/:accountId/settings/ferramentas'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'agent_tools_index',
          component: Index,
          meta: { permissions: ['administrator'] },
        },
      ],
    },
  ],
};
