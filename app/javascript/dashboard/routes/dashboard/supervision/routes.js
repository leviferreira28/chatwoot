import { frontendURL } from '../../../helper/URLHelper';
import MonitorPage from './MonitorPage.vue';

// Open to agents too: the page shows only what a team supervisor follows and tells an
// agent who supervises no team that it is for supervisors
export const routes = [
  {
    path: frontendURL('accounts/:accountId/supervision/:conversationId?'),
    name: 'supervision_index',
    component: MonitorPage,
    meta: { permissions: ['administrator', 'agent'] },
  },
];
