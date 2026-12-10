<script setup>
import { onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import EvolutionGoSettingAPI from 'dashboard/api/evolutionGoSetting';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';

// Evolution Go server of the installation, used by every WhatsApp (QR code) inbox.
// Super admins only. Until a server is saved here, the stack's own evolution-go service
// (from the server variables) is used.
const { t } = useI18n();

const isLoading = ref(true);
const isSaving = ref(false);
const isTesting = ref(false);
const keySaved = ref(false);
const usingEnvironment = ref(false);
const environmentUrl = ref('');
const form = ref({ base_url: '', api_key: '' });

const fillForm = data => {
  keySaved.value = data.api_key_saved;
  usingEnvironment.value = data.using_environment;
  environmentUrl.value = data.environment_url || '';
  form.value = { base_url: data.base_url || '', api_key: '' };
};

const errorMessage = (error, fallback) =>
  error?.response?.data?.message || fallback;

const save = async () => {
  isSaving.value = true;
  try {
    const response = await EvolutionGoSettingAPI.save(form.value);
    fillForm(response.data);
    useAlert(t('INTEGRATION_HUB.EVOLUTION_GO.SAVED'));
  } catch (error) {
    useAlert(errorMessage(error, t('INTEGRATION_HUB.EVOLUTION_GO.SAVE_ERROR')));
  } finally {
    isSaving.value = false;
  }
};

const test = async () => {
  isTesting.value = true;
  try {
    const response = await EvolutionGoSettingAPI.test();
    useAlert(response.data.message);
  } catch (error) {
    useAlert(errorMessage(error, t('INTEGRATION_HUB.EVOLUTION_GO.TEST_ERROR')));
  } finally {
    isTesting.value = false;
  }
};

onMounted(async () => {
  try {
    const response = await EvolutionGoSettingAPI.show();
    fillForm(response.data);
  } finally {
    isLoading.value = false;
  }
});
</script>

<template>
  <SettingsLayout :is-loading="isLoading">
    <template #header>
      <BaseSettingsHeader
        :title="$t('INTEGRATION_HUB.EVOLUTION_GO.TITLE')"
        :description="$t('INTEGRATION_HUB.EVOLUTION_GO.PAGE_DESCRIPTION')"
        :back-button-label="$t('INTEGRATION_HUB.BACK')"
        feature-name="integrations"
      />
    </template>
    <template #body>
      <form class="flex flex-col gap-6 max-w-2xl" @submit.prevent="save">
        <p
          v-if="usingEnvironment"
          class="mb-0 px-3 py-2 rounded-lg bg-n-teal-9/10 text-n-teal-11 text-body-main"
        >
          {{
            $t('INTEGRATION_HUB.EVOLUTION_GO.USING_STACK', {
              url: environmentUrl,
            })
          }}
        </p>

        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('INTEGRATION_HUB.EVOLUTION_GO.URL') }}
          <input
            v-model.trim="form.base_url"
            type="url"
            class="!mb-0 font-mono"
            :placeholder="$t('INTEGRATION_HUB.EVOLUTION_GO.URL_PLACEHOLDER')"
          />
        </label>

        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('INTEGRATION_HUB.EVOLUTION_GO.API_KEY') }}
          <input
            v-model.trim="form.api_key"
            type="password"
            autocomplete="new-password"
            class="!mb-0 font-mono"
            :placeholder="
              keySaved ? $t('INTEGRATION_HUB.EVOLUTION_GO.API_KEY_KEEP') : ''
            "
          />
          <span>{{ $t('INTEGRATION_HUB.EVOLUTION_GO.API_KEY_HINT') }}</span>
        </label>

        <div class="flex flex-wrap gap-2">
          <Button
            type="submit"
            :label="$t('INTEGRATION_HUB.EVOLUTION_GO.SAVE')"
            :is-loading="isSaving"
          />
          <Button
            type="button"
            :label="$t('INTEGRATION_HUB.EVOLUTION_GO.TEST')"
            :is-loading="isTesting"
            slate
            faded
            @click="test"
          />
        </div>
        <p class="mb-0 text-label-small text-n-slate-11">
          {{ $t('INTEGRATION_HUB.EVOLUTION_GO.POWERED_BY') }}
        </p>
      </form>
    </template>
  </SettingsLayout>
</template>
