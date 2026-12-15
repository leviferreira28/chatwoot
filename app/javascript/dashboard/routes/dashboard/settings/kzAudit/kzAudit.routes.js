import { frontendURL } from '../../../../helper/URLHelper';
import SettingsWrapper from '../SettingsWrapper.vue';
import KzAuditIndex from './Index.vue';

// "Auditoria": administrators and the permission groups with "Ver auditoria"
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
            permissions: ['administrator', 'kz_view_audit'],
          },
        },
      ],
    },
  ],
};
