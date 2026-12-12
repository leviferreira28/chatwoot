import { frontendURL } from '../../../../helper/URLHelper';
import SettingsWrapper from '../SettingsWrapper.vue';
import StandardMessagesIndex from './Index.vue';

export default {
  routes: [
    {
      path: frontendURL('accounts/:accountId/settings/standard-messages'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'standard_messages_index',
          component: StandardMessagesIndex,
          meta: {
            permissions: ['administrator'],
          },
        },
      ],
    },
  ],
};
