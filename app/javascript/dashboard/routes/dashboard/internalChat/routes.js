import { ROLES } from 'dashboard/constants/permissions';
import { frontendURL } from '../../../helper/URLHelper';
import InternalChatPage from './InternalChatPage.vue';

export const routes = [
  {
    path: frontendURL('accounts/:accountId/internal-chat/:roomId?'),
    name: 'internal_chat_index',
    component: InternalChatPage,
    meta: { permissions: ROLES },
  },
];
