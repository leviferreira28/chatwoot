import { frontendURL } from '../../../helper/URLHelper';
import HomePage from './HomePage.vue';
import PainelPage from './PainelPage.vue';

const permissions = ['administrator', 'agent', 'custom_role'];

export const routes = [
  {
    path: frontendURL('accounts/:accountId/inicio'),
    name: 'kz_home',
    component: HomePage,
    meta: { permissions },
  },
  {
    path: frontendURL('accounts/:accountId/painel'),
    name: 'kz_painel',
    component: PainelPage,
    meta: { permissions },
  },
];
