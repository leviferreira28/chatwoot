import { frontendURL } from '../../../../helper/URLHelper';
import SettingsWrapper from '../SettingsWrapper.vue';
import CredentialsIndex from './Index.vue';
import AiFeaturesIndex from './AiFeatures.vue';
import KnowledgeBaseIndex from './KnowledgeBase.vue';
import McpServersIndex from './McpServers.vue';

// "Credenciais", "IA", "Base de conhecimento" and "Servidores MCP": administrators only
export default {
  routes: [
    {
      path: frontendURL('accounts/:accountId/settings/credenciais'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'credentials_index',
          component: CredentialsIndex,
          meta: { permissions: ['administrator'] },
        },
      ],
    },
    {
      path: frontendURL('accounts/:accountId/settings/ia'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'ai_features_index',
          component: AiFeaturesIndex,
          meta: { permissions: ['administrator'] },
        },
      ],
    },
    {
      path: frontendURL('accounts/:accountId/settings/base-de-conhecimento'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'knowledge_base_index',
          component: KnowledgeBaseIndex,
          meta: { permissions: ['administrator'] },
        },
      ],
    },
    {
      path: frontendURL('accounts/:accountId/settings/mcp'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'mcp_servers_index',
          component: McpServersIndex,
          meta: { permissions: ['administrator'] },
        },
      ],
    },
  ],
};
