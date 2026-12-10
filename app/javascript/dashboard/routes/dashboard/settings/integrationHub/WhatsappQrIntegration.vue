<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import WhatsappQrServerAPI from 'dashboard/api/whatsappQrServer';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';

// Servers of the unofficial WhatsApp engines (Evolution Go, Evolution API), used by every
// WhatsApp (QR code) inbox of the installation. Super admins only. Until a server is
// saved here, the stack's own service (from the server variables) is used.
const { t } = useI18n();

const isLoading = ref(true);
const servers = ref([]);
const forms = ref({});
const busyAction = ref('');

const providerLabels = computed(() => ({
  evolution_go: t('INTEGRATION_HUB.WHATSAPP_QR.PROVIDERS.EVOLUTION_GO'),
  evolution_api: t('INTEGRATION_HUB.WHATSAPP_QR.PROVIDERS.EVOLUTION_API'),
}));

const applyServer = server => {
  const index = servers.value.findIndex(
    item => item.provider === server.provider
  );
  if (index === -1) servers.value.push(server);
  else servers.value.splice(index, 1, server);
  forms.value[server.provider] = {
    base_url: server.base_url || '',
    api_key: '',
  };
};

const errorMessage = (error, fallback) =>
  error?.response?.data?.message || fallback;

const save = async provider => {
  busyAction.value = `save-${provider}`;
  try {
    const response = await WhatsappQrServerAPI.save(
      provider,
      forms.value[provider]
    );
    applyServer(response.data);
    useAlert(t('INTEGRATION_HUB.WHATSAPP_QR.SAVED'));
  } catch (error) {
    useAlert(errorMessage(error, t('INTEGRATION_HUB.WHATSAPP_QR.SAVE_ERROR')));
  } finally {
    busyAction.value = '';
  }
};

const test = async provider => {
  busyAction.value = `test-${provider}`;
  try {
    const response = await WhatsappQrServerAPI.test(provider);
    useAlert(response.data.message);
  } catch (error) {
    useAlert(errorMessage(error, t('INTEGRATION_HUB.WHATSAPP_QR.TEST_ERROR')));
  } finally {
    busyAction.value = '';
  }
};

onMounted(async () => {
  try {
    const response = await WhatsappQrServerAPI.get();
    response.data.payload.forEach(applyServer);
  } finally {
    isLoading.value = false;
  }
});
</script>

<template>
  <SettingsLayout :is-loading="isLoading">
    <template #header>
      <BaseSettingsHeader
        :title="$t('INTEGRATION_HUB.WHATSAPP_QR.TITLE')"
        :description="$t('INTEGRATION_HUB.WHATSAPP_QR.PAGE_DESCRIPTION')"
        :back-button-label="$t('INTEGRATION_HUB.BACK')"
        feature-name="integrations"
      />
    </template>
    <template #body>
      <div class="flex flex-col gap-6 max-w-2xl">
        <form
          v-for="server in servers"
          :key="server.provider"
          class="flex flex-col gap-4 p-4 rounded-xl border border-n-weak bg-n-alpha-1"
          @submit.prevent="save(server.provider)"
        >
          <h3 class="text-heading-3 text-n-slate-12">
            {{ providerLabels[server.provider] }}
          </h3>
          <p
            v-if="server.environment_url"
            class="mb-0 px-3 py-2 rounded-lg bg-n-teal-9/10 text-n-teal-11 text-body-main"
          >
            {{
              $t('INTEGRATION_HUB.WHATSAPP_QR.USING_STACK', {
                url: server.environment_url,
              })
            }}
          </p>

          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.WHATSAPP_QR.URL') }}
            <input
              v-model.trim="forms[server.provider].base_url"
              type="url"
              class="!mb-0 font-mono"
              :placeholder="$t('INTEGRATION_HUB.WHATSAPP_QR.URL_PLACEHOLDER')"
            />
          </label>

          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.WHATSAPP_QR.API_KEY') }}
            <input
              v-model.trim="forms[server.provider].api_key"
              type="password"
              autocomplete="new-password"
              class="!mb-0 font-mono"
              :placeholder="
                server.api_key_saved
                  ? $t('INTEGRATION_HUB.WHATSAPP_QR.API_KEY_KEEP')
                  : ''
              "
            />
            <span>{{ $t('INTEGRATION_HUB.WHATSAPP_QR.API_KEY_HINT') }}</span>
          </label>

          <div class="flex flex-wrap gap-2">
            <Button
              type="submit"
              :label="$t('INTEGRATION_HUB.WHATSAPP_QR.SAVE')"
              :is-loading="busyAction === `save-${server.provider}`"
              sm
            />
            <Button
              type="button"
              :label="$t('INTEGRATION_HUB.WHATSAPP_QR.TEST')"
              :is-loading="busyAction === `test-${server.provider}`"
              slate
              faded
              sm
              @click="test(server.provider)"
            />
          </div>
        </form>
        <p class="mb-0 text-label-small text-n-slate-11">
          {{ $t('INTEGRATION_HUB.WHATSAPP_QR.POWERED_BY') }}
        </p>
      </div>
    </template>
  </SettingsLayout>
</template>
