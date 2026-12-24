<script setup>
import { onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useClipboard } from '@vueuse/core';
import { useAlert } from 'dashboard/composables';
import VoipSettingAPI from 'dashboard/api/voipSetting';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import IntegrationRemoval from 'dashboard/components-next/integration/IntegrationRemoval.vue';

const DEFAULT_DIAL_STRIP_PREFIX = '55';

const { t } = useI18n();
const { copy } = useClipboard();

const isLoading = ref(true);
const isSaving = ref(false);
const isRegenerating = ref(false);
const webhookUrl = ref('');
const isConfigured = ref(false);
const form = ref({
  enabled: true,
  provider_name: '',
  websocket_url: '',
  sip_domain: '',
  dial_strip_prefix: DEFAULT_DIAL_STRIP_PREFIX,
  whatsapp_route_enabled: false,
});

const fillForm = data => {
  isConfigured.value = data.configured;
  form.value = {
    enabled: data.configured ? data.enabled : true,
    provider_name: data.provider_name || '',
    websocket_url: data.websocket_url || '',
    sip_domain: data.sip_domain || '',
    dial_strip_prefix: data.configured
      ? data.dial_strip_prefix
      : DEFAULT_DIAL_STRIP_PREFIX,
    whatsapp_route_enabled: !!data.whatsapp_route_enabled,
  };
  webhookUrl.value = data.webhook_url || '';
};

const save = async () => {
  isSaving.value = true;
  try {
    const response = await VoipSettingAPI.save(form.value);
    fillForm(response.data);
    useAlert(t('INTEGRATION_HUB.PHONE.SAVED'));
  } catch (error) {
    useAlert(
      error?.response?.data?.message || t('INTEGRATION_HUB.PHONE.SAVE_ERROR')
    );
  } finally {
    isSaving.value = false;
  }
};

const copyWebhookUrl = async () => {
  await copy(webhookUrl.value);
  useAlert(t('INTEGRATION_HUB.PHONE.COPIED'));
};

const regenerateWebhookUrl = async () => {
  isRegenerating.value = true;
  try {
    const response = await VoipSettingAPI.regenerateWebhookToken();
    fillForm(response.data);
    useAlert(t('INTEGRATION_HUB.PHONE.REGENERATED'));
  } catch (error) {
    useAlert(t('INTEGRATION_HUB.PHONE.SAVE_ERROR'));
  } finally {
    isRegenerating.value = false;
  }
};

const load = async () => {
  const response = await VoipSettingAPI.show();
  fillForm(response.data);
};

const removeSetting = () => VoipSettingAPI.remove();

onMounted(async () => {
  try {
    await load();
  } finally {
    isLoading.value = false;
  }
});
</script>

<template>
  <SettingsLayout :is-loading="isLoading">
    <template #header>
      <BaseSettingsHeader
        :title="$t('INTEGRATION_HUB.PHONE.TITLE')"
        :description="$t('INTEGRATION_HUB.PHONE.PAGE_DESCRIPTION')"
        :back-button-label="$t('INTEGRATION_HUB.BACK')"
        feature-name="integrations"
      />
    </template>
    <template #body>
      <div class="flex flex-col gap-8 max-w-2xl">
        <section class="flex flex-col gap-4">
          <label
            v-if="isConfigured"
            class="flex items-center gap-3 text-body-main text-n-slate-12"
          >
            <Switch v-model="form.enabled" />
            {{ $t('INTEGRATION_HUB.PHONE.ENABLED') }}
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.PHONE.PROVIDER_NAME') }}
            <input
              v-model="form.provider_name"
              type="text"
              maxlength="60"
              class="!mb-0"
              :placeholder="$t('INTEGRATION_HUB.PHONE.PROVIDER_PLACEHOLDER')"
            />
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.PHONE.WEBSOCKET_URL') }}
            <input
              v-model.trim="form.websocket_url"
              type="url"
              class="!mb-0 font-mono"
              :placeholder="
                $t('INTEGRATION_HUB.PHONE.WEBSOCKET_URL_PLACEHOLDER')
              "
            />
            <span>{{ $t('INTEGRATION_HUB.PHONE.WEBSOCKET_URL_HINT') }}</span>
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.PHONE.SIP_DOMAIN') }}
            <input
              v-model.trim="form.sip_domain"
              type="text"
              class="!mb-0 font-mono"
              :placeholder="$t('INTEGRATION_HUB.PHONE.SIP_DOMAIN_PLACEHOLDER')"
            />
          </label>
          <label
            class="flex flex-col gap-1 max-w-xs text-label-small text-n-slate-11"
          >
            {{ $t('INTEGRATION_HUB.PHONE.DIAL_STRIP_PREFIX') }}
            <input
              v-model.trim="form.dial_strip_prefix"
              type="text"
              inputmode="numeric"
              maxlength="4"
              class="!mb-0 font-mono"
            />
            <span>{{
              $t('INTEGRATION_HUB.PHONE.DIAL_STRIP_PREFIX_HINT')
            }}</span>
          </label>
          <div class="flex flex-col gap-2 p-3 rounded-lg border border-n-weak">
            <label class="flex items-start gap-2 text-sm text-n-slate-12">
              <input
                v-model="form.whatsapp_route_enabled"
                type="checkbox"
                class="!mb-0 mt-0.5"
              />
              <span class="flex flex-col">
                {{ $t('INTEGRATION_HUB.PHONE.WHATSAPP_ROUTE') }}
                <span class="text-label-small text-n-slate-11">
                  {{ $t('INTEGRATION_HUB.PHONE.WHATSAPP_ROUTE_HINT') }}
                </span>
              </span>
            </label>
          </div>
          <Button
            :label="$t('INTEGRATION_HUB.PHONE.SAVE')"
            :is-loading="isSaving"
            class="self-start"
            @click="save"
          />
          <p class="text-body-main text-n-slate-11">
            {{ $t('INTEGRATION_HUB.PHONE.EXTENSIONS_HINT') }}
          </p>
        </section>

        <section v-if="webhookUrl" class="flex flex-col gap-3">
          <h2 class="text-heading-3 text-n-slate-12">
            {{ $t('INTEGRATION_HUB.PHONE.WEBHOOK_TITLE') }}
          </h2>
          <p class="text-body-main text-n-slate-11">
            {{ $t('INTEGRATION_HUB.PHONE.WEBHOOK_HINT') }}
          </p>
          <div class="flex items-center gap-2">
            <input
              :value="webhookUrl"
              type="text"
              readonly
              class="!mb-0 flex-1 font-mono text-label-small"
            />
            <Button
              :label="$t('INTEGRATION_HUB.PHONE.COPY')"
              icon="i-lucide-copy"
              slate
              faded
              sm
              @click="copyWebhookUrl"
            />
          </div>
          <Button
            :label="$t('INTEGRATION_HUB.PHONE.REGENERATE')"
            :is-loading="isRegenerating"
            icon="i-lucide-refresh-cw"
            ruby
            faded
            sm
            class="self-start"
            @click="regenerateWebhookUrl"
          />
        </section>

        <IntegrationRemoval
          v-if="isConfigured"
          :impact="$t('INTEGRATION_REMOVAL.IMPACT.PHONE')"
          :remove="removeSetting"
          @removed="load"
        />
      </div>
    </template>
  </SettingsLayout>
</template>
