<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import VoipSettingAPI from 'dashboard/api/voipSetting';
import HubsoftSettingAPI from 'dashboard/api/hubsoftSetting';
import CopilotSettingAPI from 'dashboard/api/copilotSetting';
import TranscriptionSettingAPI from 'dashboard/api/transcriptionSetting';
import ZapsignSettingAPI from 'dashboard/api/zapsignSetting';
import KzSignatureSettingAPI from 'dashboard/api/kzSignatureSetting';
import { useAccount } from 'dashboard/composables/useAccount';
import { useMapGetter } from 'dashboard/composables/store';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';

// Every integration of the account in one place: our own and Chatwoot's apps
const { t } = useI18n();

const isPhoneConfigured = ref(false);
const isHubsoftConfigured = ref(false);
const isCopilotConfigured = ref(false);
const isTranscriptionConfigured = ref(false);
const isZapsignConfigured = ref(false);
const isKzSignatureReady = ref(false);
// The Assinatura KzChat only for accounts whose plan includes it
const { isCloudFeatureEnabled } = useAccount();
const hasKzSignature = computed(() => isCloudFeatureEnabled('kz_signature'));
const currentUser = useMapGetter('getCurrentUser');
// The WhatsApp QR servers are installation-wide, so only super admins manage them
const isSuperAdmin = computed(() => currentUser.value?.type === 'SuperAdmin');

const cards = computed(() => [
  {
    key: 'phone',
    icon: 'i-lucide-phone',
    title: t('INTEGRATION_HUB.PHONE.TITLE'),
    description: t('INTEGRATION_HUB.PHONE.DESCRIPTION'),
    status: isPhoneConfigured.value
      ? t('INTEGRATION_HUB.CONNECTED')
      : t('INTEGRATION_HUB.NOT_CONFIGURED'),
    isConnected: isPhoneConfigured.value,
    to: { name: 'settings_integration_phone' },
  },
  ...(isSuperAdmin.value
    ? [
        {
          key: 'whatsapp_qr',
          icon: 'i-lucide-qr-code',
          title: t('INTEGRATION_HUB.WHATSAPP_QR.TITLE'),
          description: t('INTEGRATION_HUB.WHATSAPP_QR.DESCRIPTION'),
          status: '',
          isConnected: false,
          to: { name: 'settings_integration_whatsapp_qr' },
        },
      ]
    : []),
  {
    key: 'hubsoft',
    icon: 'i-lucide-router',
    title: t('INTEGRATION_HUB.HUBSOFT.TITLE'),
    description: t('INTEGRATION_HUB.HUBSOFT.DESCRIPTION'),
    status: isHubsoftConfigured.value
      ? t('INTEGRATION_HUB.CONNECTED')
      : t('INTEGRATION_HUB.NOT_CONFIGURED'),
    isConnected: isHubsoftConfigured.value,
    to: { name: 'settings_integration_hubsoft' },
  },
  {
    key: 'zapsign',
    icon: 'i-lucide-file-signature',
    title: t('INTEGRATION_HUB.ZAPSIGN.TITLE'),
    description: t('INTEGRATION_HUB.ZAPSIGN.DESCRIPTION'),
    status: isZapsignConfigured.value
      ? t('INTEGRATION_HUB.CONNECTED')
      : t('INTEGRATION_HUB.NOT_CONFIGURED'),
    isConnected: isZapsignConfigured.value,
    to: { name: 'settings_integration_zapsign' },
  },
  ...(hasKzSignature.value
    ? [
        {
          key: 'kz_signature',
          icon: 'i-lucide-pen-line',
          title: t('KZ_SIGNATURE.TITLE'),
          description: t('KZ_SIGNATURE.DESCRIPTION'),
          status: isKzSignatureReady.value
            ? t('INTEGRATION_HUB.CONNECTED')
            : t('INTEGRATION_HUB.NOT_CONFIGURED'),
          isConnected: isKzSignatureReady.value,
          to: { name: 'settings_integration_kz_signature' },
        },
      ]
    : []),
  {
    key: 'copilot',
    icon: 'i-ph-sparkle-fill',
    title: t('INTEGRATION_HUB.COPILOT.TITLE'),
    description: t('INTEGRATION_HUB.COPILOT.DESCRIPTION'),
    status: isCopilotConfigured.value
      ? t('INTEGRATION_HUB.CONNECTED')
      : t('INTEGRATION_HUB.NOT_CONFIGURED'),
    isConnected: isCopilotConfigured.value,
    to: { name: 'settings_integration_copilot' },
  },
  {
    key: 'transcription',
    icon: 'i-lucide-audio-lines',
    title: t('INTEGRATION_HUB.TRANSCRIPTION.TITLE'),
    description: t('INTEGRATION_HUB.TRANSCRIPTION.DESCRIPTION'),
    status: isTranscriptionConfigured.value
      ? t('INTEGRATION_HUB.CONNECTED')
      : t('INTEGRATION_HUB.NOT_CONFIGURED'),
    isConnected: isTranscriptionConfigured.value,
    to: { name: 'settings_integration_transcription' },
  },
  {
    key: 'apps',
    icon: 'i-lucide-blocks',
    title: t('INTEGRATION_HUB.APPS.TITLE'),
    description: t('INTEGRATION_HUB.APPS.DESCRIPTION'),
    status: '',
    isConnected: false,
    to: { name: 'settings_applications' },
  },
]);

onMounted(async () => {
  const [phone, hubsoft, copilot, transcription, zapsign] =
    await Promise.allSettled([
      VoipSettingAPI.show(),
      HubsoftSettingAPI.show(),
      CopilotSettingAPI.show(),
      TranscriptionSettingAPI.show(),
      ZapsignSettingAPI.show(),
    ]);
  isPhoneConfigured.value =
    phone.status === 'fulfilled' && phone.value.data.configured;
  isHubsoftConfigured.value =
    hubsoft.status === 'fulfilled' && hubsoft.value.data.configured;
  isCopilotConfigured.value =
    copilot.status === 'fulfilled' && copilot.value.data.configured;
  isTranscriptionConfigured.value =
    transcription.status === 'fulfilled' && transcription.value.data.configured;
  isZapsignConfigured.value =
    zapsign.status === 'fulfilled' && zapsign.value.data.configured;
  if (hasKzSignature.value) {
    try {
      const { data } = await KzSignatureSettingAPI.show();
      isKzSignatureReady.value = data.ready;
    } catch (error) {
      isKzSignatureReady.value = false;
    }
  }
});
</script>

<template>
  <SettingsLayout>
    <template #header>
      <BaseSettingsHeader
        :title="$t('INTEGRATION_HUB.HEADER')"
        :description="$t('INTEGRATION_HUB.DESCRIPTION')"
        feature-name="integrations"
      />
    </template>
    <template #body>
      <div class="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
        <component
          :is="card.to ? 'router-link' : 'div'"
          v-for="card in cards"
          :key="card.key"
          :to="card.to || undefined"
          class="flex flex-col gap-3 p-5 rounded-xl outline outline-1 -outline-offset-1 outline-n-weak"
          :class="card.to ? 'hover:bg-n-alpha-1' : 'opacity-60'"
        >
          <div class="flex items-center justify-between gap-2">
            <span
              class="grid place-content-center size-10 rounded-lg bg-n-brand/10 text-n-brand"
            >
              <span class="size-5" :class="card.icon" />
            </span>
            <span
              v-if="card.status"
              class="px-2 py-0.5 rounded-md text-label-small"
              :class="
                card.isConnected
                  ? 'bg-n-teal-9/10 text-n-teal-11'
                  : 'bg-n-alpha-2 text-n-slate-11'
              "
            >
              {{ card.status }}
            </span>
          </div>
          <h3 class="text-heading-3 text-n-slate-12">{{ card.title }}</h3>
          <p class="text-body-main text-n-slate-11">{{ card.description }}</p>
        </component>
      </div>
    </template>
  </SettingsLayout>
</template>
