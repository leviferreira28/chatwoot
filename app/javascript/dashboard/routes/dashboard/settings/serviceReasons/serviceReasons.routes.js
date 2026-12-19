import { frontendURL } from '../../../../helper/URLHelper';
import SettingsWrapper from '../SettingsWrapper.vue';
import Index from './Index.vue';

// "Motivos de atendimento" of the AI agents: administrators only
export default {
  routes: [
    {
      path: frontendURL('accounts/:accountId/settings/motivos'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'service_reasons_index',
          component: Index,
          meta: { permissions: ['administrator'] },
        },
      ],
    },
  ],
};
