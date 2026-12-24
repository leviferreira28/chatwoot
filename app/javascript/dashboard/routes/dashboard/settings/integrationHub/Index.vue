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

// Each integration: 'connected', 'disabled' (saved but turned off) or 'none'
const states = ref({});
const STATE_LABELS = {
  connected: 'INTEGRATION_HUB.CONNECTED',
  disabled: 'INTEGRATION_HUB.DISABLED',
  none: 'INTEGRATION_HUB.NOT_CONFIGURED',
};
const stateOf = (saved, enabled) => {
  if (!saved) return 'none';
  return enabled ? 'connected' : 'disabled';
};
const statusOf = key => t(STATE_LABELS[states.value[key] || 'none']);
const isConnected = key => states.value[key] === 'connected';
// The KzSign only for accounts whose plan includes it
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
    status: statusOf('phone'),
    isConnected: isConnected('phone'),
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
    status: statusOf('hubsoft'),
    isConnected: isConnected('hubsoft'),
    to: { name: 'settings_integration_hubsoft' },
  },
  {
    key: 'zapsign',
    icon: 'i-lucide-file-signature',
    title: t('INTEGRATION_HUB.ZAPSIGN.TITLE'),
    description: t('INTEGRATION_HUB.ZAPSIGN.DESCRIPTION'),
    status: statusOf('zapsign'),
    isConnected: isConnected('zapsign'),
    to: { name: 'settings_integration_zapsign' },
  },
  ...(hasKzSignature.value
    ? [
        {
          key: 'kz_signature',
          icon: 'i-lucide-pen-line',
          title: t('KZ_SIGNATURE.TITLE'),
          description: t('KZ_SIGNATURE.DESCRIPTION'),
          status: statusOf('kz_signature'),
          isConnected: isConnected('kz_signature'),
          to: { name: 'settings_integration_kz_signature' },
        },
      ]
    : []),
  {
    key: 'copilot',
    icon: 'i-ph-sparkle-fill',
    title: t('INTEGRATION_HUB.COPILOT.TITLE'),
    description: t('INTEGRATION_HUB.COPILOT.DESCRIPTION'),
    status: statusOf('copilot'),
    isConnected: isConnected('copilot'),
    to: { name: 'settings_integration_copilot' },
  },
  {
    key: 'transcription',
    icon: 'i-lucide-audio-lines',
    title: t('INTEGRATION_HUB.TRANSCRIPTION.TITLE'),
    description: t('INTEGRATION_HUB.TRANSCRIPTION.DESCRIPTION'),
    status: statusOf('transcription'),
    isConnected: isConnected('transcription'),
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

const dataOf = result =>
  result.status === 'fulfilled' ? result.value.data : {};

onMounted(async () => {
  const [phone, hubsoft, copilot, transcription, zapsign] = (
    await Promise.allSettled([
      VoipSettingAPI.show(),
      HubsoftSettingAPI.show(),
      CopilotSettingAPI.show(),
      TranscriptionSettingAPI.show(),
      ZapsignSettingAPI.show(),
    ])
  ).map(dataOf);
  states.value = {
    phone: stateOf(phone.configured, phone.enabled),
    hubsoft: stateOf(hubsoft.configured, hubsoft.enabled),
    copilot: stateOf(copilot.has_api_key, copilot.enabled),
    transcription: stateOf(transcription.has_api_key, transcription.enabled),
    zapsign: stateOf(zapsign.configured, zapsign.enabled),
  };
  if (!hasKzSignature.value) return;
  try {
    const { data } = await KzSignatureSettingAPI.show();
    states.value = {
      ...states.value,
      kz_signature: stateOf(data.configured, data.enabled),
    };
  } catch (error) {
    // Without the module the card shows "not configured"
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
                  : states[card.key] === 'disabled'
                    ? 'bg-n-amber-9/10 text-n-amber-11'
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
