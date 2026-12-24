<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute, useRouter } from 'vue-router';
import { useMapGetter } from 'dashboard/composables/store';
import { useAlert } from 'dashboard/composables';
import WhatsappQrServerAPI from 'dashboard/api/whatsappQrServer';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import IntegrationRemoval from 'dashboard/components-next/integration/IntegrationRemoval.vue';

// Servers of the unofficial WhatsApp engines (Evolution Go, Evolution API), used by every
// WhatsApp (QR code) inbox of the installation. Super admins only. Until a server is
// saved here, the stack's own service (from the server variables) is used.
const { t } = useI18n();

const isLoading = ref(true);
const servers = ref([]);
const forms = ref({});
const busyAction = ref('');
const licenses = ref({});

const route = useRoute();
const router = useRouter();
const accountId = useMapGetter('getCurrentAccountId');

const errorMessage = (error, fallback) =>
  error?.response?.data?.message || fallback;

// Engine license: recent Evolution engines only work after a free activation on the
// Evolution Foundation licensing server
const LICENSE_STATES = {
  active: { key: 'ACTIVE', classes: 'bg-n-teal-9/10 text-n-teal-11' },
  inactive: { key: 'INACTIVE', classes: 'bg-n-amber-9/10 text-n-amber-11' },
  not_required: {
    key: 'NOT_REQUIRED',
    classes: 'bg-n-alpha-2 text-n-slate-11',
  },
  unknown: { key: 'UNKNOWN', classes: 'bg-n-alpha-2 text-n-slate-11' },
};
const licenseState = provider =>
  LICENSE_STATES[licenses.value[provider]?.status] || LICENSE_STATES.unknown;
const licenseLabel = provider => {
  const labels = {
    ACTIVE: t('INTEGRATION_HUB.WHATSAPP_QR.LICENSE.ACTIVE'),
    INACTIVE: t('INTEGRATION_HUB.WHATSAPP_QR.LICENSE.INACTIVE'),
    NOT_REQUIRED: t('INTEGRATION_HUB.WHATSAPP_QR.LICENSE.NOT_REQUIRED'),
    UNKNOWN: t('INTEGRATION_HUB.WHATSAPP_QR.LICENSE.UNKNOWN'),
  };
  return labels[licenseState(provider).key];
};

const loadLicense = async provider => {
  try {
    const response = await WhatsappQrServerAPI.license(provider);
    licenses.value[provider] = response.data;
  } catch (error) {
    licenses.value[provider] = { status: 'unknown' };
  }
};

// The licensing server brings the browser back here with ?license=active|error
const activateLicense = async provider => {
  busyAction.value = `license-${provider}`;
  try {
    const response = await WhatsappQrServerAPI.registerLicense(
      provider,
      accountId.value
    );
    window.location.href = response.data.register_url;
  } catch (error) {
    useAlert(
      errorMessage(error, t('INTEGRATION_HUB.WHATSAPP_QR.LICENSE.START_ERROR'))
    );
    busyAction.value = '';
  }
};

const showLicenseResult = () => {
  const result = route.query.license;
  if (!result) return;
  useAlert(
    result === 'active'
      ? t('INTEGRATION_HUB.WHATSAPP_QR.LICENSE.DONE')
      : t('INTEGRATION_HUB.WHATSAPP_QR.LICENSE.FAILED')
  );
  router.replace({ query: { ...route.query, license: undefined } });
};

const providerLabels = computed(() => ({
  evolution_go: t('INTEGRATION_HUB.WHATSAPP_QR.PROVIDERS.EVOLUTION_GO'),
  evolution_api: t('INTEGRATION_HUB.WHATSAPP_QR.PROVIDERS.EVOLUTION_API'),
  zapo: t('INTEGRATION_HUB.WHATSAPP_QR.PROVIDERS.ZAPO'),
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

// Back to the stack's own service: the form shows it again
const removeServer = async provider => {
  const response = await WhatsappQrServerAPI.remove(provider);
  applyServer(response.data);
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
    showLicenseResult();
    servers.value.forEach(server => loadLicense(server.provider));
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
        <div
          v-for="server in servers"
          :key="server.provider"
          class="flex flex-col gap-3"
        >
          <form
            class="flex flex-col gap-4 p-4 rounded-xl border border-n-weak bg-n-alpha-1"
            @submit.prevent="save(server.provider)"
          >
            <div class="flex flex-wrap items-center justify-between gap-2">
              <h3 class="text-heading-3 text-n-slate-12">
                {{ providerLabels[server.provider] }}
              </h3>
              <span
                v-if="licenses[server.provider]"
                class="px-2 py-0.5 rounded-md text-label-small"
                :class="licenseState(server.provider).classes"
              >
                {{ licenseLabel(server.provider) }}
              </span>
            </div>
            <div
              v-if="licenses[server.provider]?.status === 'inactive'"
              class="flex flex-col gap-2 p-3 rounded-lg bg-n-amber-9/10"
            >
              <p class="mb-0 text-body-main text-n-amber-11">
                {{ $t('INTEGRATION_HUB.WHATSAPP_QR.LICENSE.EXPLAIN') }}
              </p>
              <div>
                <Button
                  type="button"
                  :label="$t('INTEGRATION_HUB.WHATSAPP_QR.LICENSE.ACTIVATE')"
                  :is-loading="busyAction === `license-${server.provider}`"
                  amber
                  sm
                  @click="activateLicense(server.provider)"
                />
              </div>
            </div>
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
          <IntegrationRemoval
            v-if="server.configured"
            :impact="$t('INTEGRATION_REMOVAL.IMPACT.WHATSAPP_QR')"
            :remove="() => removeServer(server.provider)"
          />
        </div>
        <p class="mb-0 text-label-small text-n-slate-11">
          {{ $t('INTEGRATION_HUB.WHATSAPP_QR.POWERED_BY') }}
        </p>
      </div>
    </template>
  </SettingsLayout>
</template>
