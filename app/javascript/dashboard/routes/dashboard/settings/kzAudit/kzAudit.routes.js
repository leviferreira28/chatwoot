import { frontendURL } from '../../../../helper/URLHelper';
import SettingsWrapper from '../SettingsWrapper.vue';
import KzAuditIndex from './Index.vue';

// "Auditoria": administrators only (a permission of its own comes with the permission groups)
export default {
  routes: [
    {
      path: frontendURL('accounts/:accountId/settings/auditoria'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'kz_audit_index',
          component: KzAuditIndex,
          meta: {
            permissions: ['administrator'],
          },
        },
      ],
    },
  ],
};
