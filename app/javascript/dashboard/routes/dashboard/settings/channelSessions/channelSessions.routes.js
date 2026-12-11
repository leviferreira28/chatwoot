import { frontendURL } from '../../../../helper/URLHelper';
import SettingsWrapper from '../SettingsWrapper.vue';
import ChannelSessionsIndex from './Index.vue';

export default {
  routes: [
    {
      path: frontendURL('accounts/:accountId/settings/channel-sessions'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'channel_sessions_index',
          component: ChannelSessionsIndex,
          meta: {
            permissions: ['administrator'],
          },
        },
      ],
    },
  ],
};
