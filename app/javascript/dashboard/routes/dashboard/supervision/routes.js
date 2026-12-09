import { frontendURL } from '../../../helper/URLHelper';
import SupervisionPage from './SupervisionPage.vue';

export const routes = [
  {
    path: frontendURL('accounts/:accountId/supervision/:conversationId?'),
    name: 'supervision_index',
    component: SupervisionPage,
    meta: { permissions: ['administrator'] },
  },
];
