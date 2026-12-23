import { frontendURL } from '../../../../helper/URLHelper';
import SettingsWrapper from '../SettingsWrapper.vue';
import Index from './Index.vue';
import PhoneIntegration from './PhoneIntegration.vue';
import HubsoftIntegration from './HubsoftIntegration.vue';
import CopilotIntegration from './CopilotIntegration.vue';
import TranscriptionIntegration from './TranscriptionIntegration.vue';
import WhatsappQrIntegration from './WhatsappQrIntegration.vue';
import ZapsignIntegration from './ZapsignIntegration.vue';
import KzSignatureIntegration from './KzSignatureIntegration.vue';
import { FEATURE_FLAGS } from '../../../../featureFlags';

export default {
  routes: [
    {
      path: frontendURL('accounts/:accountId/settings/integration'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'settings_integration_hub',
          meta: {
            permissions: ['administrator'],
          },
          component: Index,
        },
        {
          path: 'phone',
          name: 'settings_integration_phone',
          meta: {
            permissions: ['administrator'],
          },
          component: PhoneIntegration,
        },
        {
          path: 'hubsoft',
          name: 'settings_integration_hubsoft',
          meta: {
            permissions: ['administrator'],
          },
          component: HubsoftIntegration,
        },
        {
          path: 'copilot',
          name: 'settings_integration_copilot',
          meta: {
            permissions: ['administrator'],
          },
          component: CopilotIntegration,
        },
        {
          path: 'transcription',
          name: 'settings_integration_transcription',
          meta: {
            permissions: ['administrator'],
          },
          component: TranscriptionIntegration,
        },
        {
          path: 'whatsapp-qr',
          name: 'settings_integration_whatsapp_qr',
          meta: {
            permissions: ['administrator'],
          },
          component: WhatsappQrIntegration,
        },
        {
          path: 'zapsign',
          name: 'settings_integration_zapsign',
          meta: {
            permissions: ['administrator'],
          },
          component: ZapsignIntegration,
        },
        {
          path: 'kz-signature',
          name: 'settings_integration_kz_signature',
          meta: {
            permissions: ['administrator'],
            featureFlag: FEATURE_FLAGS.KZ_SIGNATURE,
          },
          component: KzSignatureIntegration,
        },
      ],
    },
  ],
};
