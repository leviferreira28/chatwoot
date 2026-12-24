<script setup>
import { onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import ZapsignSettingAPI from 'dashboard/api/zapsignSetting';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import IntegrationRemoval from 'dashboard/components-next/integration/IntegrationRemoval.vue';
import ContractModelsForm from './ContractModelsForm.vue';

// Integração › ZapSign: the key (production or test environment) and, once it works, the
// contract model of each kind of term. Everything about ZapSign in one place: the
// conversation's Contratos tab and the AI agents' gerar_contrato read from here. It can be
// turned off (key and models kept) or removed (both erased).
const ENVIRONMENTS = ['production', 'sandbox'];
const { t } = useI18n();

const isLoading = ref(true);
const isSaving = ref(false);
const isTesting = ref(false);
const setting = ref({ configured: false, masked_key: '', models: {} });
const apiKey = ref('');
const environment = ref('production');
// Re-reads the ZapSign models after the key changes
const modelsVersion = ref(0);

const apply = data => {
  setting.value = data;
  environment.value = data.environment;
};

const errorOf = (error, fallback) => error?.response?.data?.error || fallback;

const saveKey = async () => {
  isSaving.value = true;
  try {
    const { data } = await ZapsignSettingAPI.save({
      api_key: apiKey.value.trim() || undefined,
      environment: environment.value,
    });
    apply(data);
    apiKey.value = '';
    modelsVersion.value += 1;
    useAlert(t('INTEGRATION_HUB.ZAPSIGN.SAVED'));
  } catch (error) {
    useAlert(errorOf(error, t('INTEGRATION_HUB.ZAPSIGN.SAVE_ERROR')));
  } finally {
    isSaving.value = false;
  }
};

const testKey = async () => {
  isTesting.value = true;
  try {
    const { data } = await ZapsignSettingAPI.test();
    useAlert(data.message);
  } catch (error) {
    useAlert(errorOf(error, t('INTEGRATION_HUB.ZAPSIGN.TEST_ERROR')));
  } finally {
    isTesting.value = false;
  }
};

const saveModels = async models => {
  isSaving.value = true;
  try {
    const { data } = await ZapsignSettingAPI.save({ models });
    apply(data);
    useAlert(t('INTEGRATION_HUB.ZAPSIGN.MODELS_SAVED'));
  } catch (error) {
    useAlert(errorOf(error, t('INTEGRATION_HUB.ZAPSIGN.SAVE_ERROR')));
  } finally {
    isSaving.value = false;
  }
};

// Turned on or off at once, keeping the key and the models
const toggle = async enabled => {
  isSaving.value = true;
  try {
    const { data } = await ZapsignSettingAPI.save({ enabled });
    apply(data);
    useAlert(t('INTEGRATION_HUB.ZAPSIGN.SAVED'));
  } catch (error) {
    useAlert(errorOf(error, t('INTEGRATION_HUB.ZAPSIGN.SAVE_ERROR')));
  } finally {
    isSaving.value = false;
  }
};

const load = async () => {
  const { data } = await ZapsignSettingAPI.show();
  apply(data);
};

const removeSetting = () => ZapsignSettingAPI.remove();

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
        :title="$t('INTEGRATION_HUB.ZAPSIGN.TITLE')"
        :description="$t('INTEGRATION_HUB.ZAPSIGN.PAGE_DESCRIPTION')"
        :back-button-label="$t('INTEGRATION_HUB.BACK')"
        feature-name="integrations"
      />
    </template>
    <template #body>
      <div class="flex flex-col gap-6 max-w-2xl">
        <label
          v-if="setting.configured"
          class="flex items-center gap-3 text-body-main text-n-slate-12"
        >
          <Switch
            :model-value="setting.enabled"
            :disabled="isSaving"
            @update:model-value="toggle"
          />
          {{ $t('INTEGRATION_HUB.ZAPSIGN.ENABLED') }}
        </label>
        <section class="flex flex-col gap-4">
          <span class="text-heading-3 text-n-slate-12">
            {{ $t('INTEGRATION_HUB.ZAPSIGN.KEY_TITLE') }}
          </span>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.ZAPSIGN.ENVIRONMENT') }}
            <select v-model="environment" class="!mb-0">
              <option v-for="item in ENVIRONMENTS" :key="item" :value="item">
                {{ $t(`INTEGRATION_HUB.ZAPSIGN.ENVIRONMENTS.${item}`) }}
              </option>
            </select>
            <span>{{ $t('INTEGRATION_HUB.ZAPSIGN.ENVIRONMENT_HINT') }}</span>
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.ZAPSIGN.API_KEY') }}
            <input
              v-model="apiKey"
              type="password"
              autocomplete="off"
              class="!mb-0"
              :placeholder="
                setting.configured
                  ? setting.masked_key
                  : $t('INTEGRATION_HUB.ZAPSIGN.API_KEY_PLACEHOLDER')
              "
            />
            <span>
              {{
                setting.configured
                  ? $t('INTEGRATION_HUB.ZAPSIGN.API_KEY_KEEP')
                  : $t('INTEGRATION_HUB.ZAPSIGN.API_KEY_HINT')
              }}
            </span>
          </label>
          <div class="flex gap-2">
            <Button
              :label="$t('INTEGRATION_HUB.ZAPSIGN.SAVE')"
              :is-loading="isSaving"
              :disabled="!setting.configured && !apiKey.trim()"
              sm
              @click="saveKey"
            />
            <Button
              v-if="setting.configured"
              :label="$t('INTEGRATION_HUB.ZAPSIGN.TEST')"
              :is-loading="isTesting"
              slate
              faded
              sm
              @click="testKey"
            />
          </div>
        </section>

        <section
          v-if="setting.configured"
          class="flex flex-col gap-3 pt-6 border-t border-n-weak"
        >
          <ContractModelsForm
            :key="modelsVersion"
            :models="setting.models"
            :is-saving="isSaving"
            @save="saveModels"
          />
        </section>
        <p class="text-label-small text-n-slate-11">
          {{ $t('INTEGRATION_HUB.ZAPSIGN.USAGE_HINT') }}
        </p>
        <IntegrationRemoval
          v-if="setting.configured"
          :impact="$t('INTEGRATION_REMOVAL.IMPACT.ZAPSIGN')"
          :remove="removeSetting"
          @removed="load"
        />
      </div>
    </template>
  </SettingsLayout>
</template>
