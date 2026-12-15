import { frontendURL } from '../../../../helper/URLHelper';
import SettingsWrapper from '../SettingsWrapper.vue';
import PermissionGroupsIndex from './Index.vue';

// "Grupos de permissão": administrators only
export default {
  routes: [
    {
      path: frontendURL('accounts/:accountId/settings/grupos-de-permissao'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'permission_groups_index',
          component: PermissionGroupsIndex,
          meta: {
            permissions: ['administrator'],
          },
        },
      ],
    },
  ],
};
