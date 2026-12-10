<script setup>
import { onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import TranscriptionSettingAPI from 'dashboard/api/transcriptionSetting';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';

// Audio transcription with GroqCloud (Whisper): the text shows under each audio of the
// customer, of the agents, or both
const { t } = useI18n();

const LANGUAGES = ['pt', 'en', 'es', ''];

const isLoading = ref(true);
const isSaving = ref(false);
const hasApiKey = ref(false);
const models = ref([]);
const form = ref({
  enabled: false,
  transcribe_incoming: true,
  transcribe_outgoing: false,
  api_key: '',
  language: 'pt',
  model: 'whisper-large-v3',
});

const languageLabel = code =>
  code
    ? t(`INTEGRATION_HUB.TRANSCRIPTION.LANGUAGES.${code.toUpperCase()}`)
    : t('INTEGRATION_HUB.TRANSCRIPTION.LANGUAGES.AUTO');

const fillForm = data => {
  hasApiKey.value = data.has_api_key;
  models.value = data.models;
  form.value = {
    enabled: data.enabled,
    transcribe_incoming: data.transcribe_incoming,
    transcribe_outgoing: data.transcribe_outgoing,
    api_key: '',
    language: data.language,
    model: data.model,
  };
};

const save = async () => {
  isSaving.value = true;
  try {
    const response = await TranscriptionSettingAPI.save(form.value);
    fillForm(response.data);
    useAlert(t('INTEGRATION_HUB.TRANSCRIPTION.SAVED'));
  } catch (error) {
    useAlert(
      error?.response?.data?.message ||
        t('INTEGRATION_HUB.TRANSCRIPTION.SAVE_ERROR')
    );
  } finally {
    isSaving.value = false;
  }
};

onMounted(async () => {
  try {
    const response = await TranscriptionSettingAPI.show();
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
        :title="$t('INTEGRATION_HUB.TRANSCRIPTION.TITLE')"
        :description="$t('INTEGRATION_HUB.TRANSCRIPTION.PAGE_DESCRIPTION')"
        :back-button-label="$t('INTEGRATION_HUB.BACK')"
        feature-name="integrations"
      />
    </template>
    <template #body>
      <form class="flex flex-col gap-6 max-w-2xl" @submit.prevent="save">
        <label class="flex items-start gap-3 text-body-main text-n-slate-12">
          <Switch v-model="form.enabled" />
          <span class="flex flex-col">
            {{ $t('INTEGRATION_HUB.TRANSCRIPTION.ENABLED') }}
            <span class="text-label-small text-n-slate-11">
              {{ $t('INTEGRATION_HUB.TRANSCRIPTION.ENABLED_HINT') }}
            </span>
          </span>
        </label>

        <label class="flex items-start gap-3 text-body-main text-n-slate-12">
          <Switch v-model="form.transcribe_incoming" />
          {{ $t('INTEGRATION_HUB.TRANSCRIPTION.INCOMING') }}
        </label>

        <label class="flex items-start gap-3 text-body-main text-n-slate-12">
          <Switch v-model="form.transcribe_outgoing" />
          <span class="flex flex-col">
            {{ $t('INTEGRATION_HUB.TRANSCRIPTION.OUTGOING') }}
            <span class="text-label-small text-n-slate-11">
              {{ $t('INTEGRATION_HUB.TRANSCRIPTION.OUTGOING_HINT') }}
            </span>
          </span>
        </label>

        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('INTEGRATION_HUB.TRANSCRIPTION.API_KEY') }}
          <input
            v-model.trim="form.api_key"
            type="password"
            autocomplete="new-password"
            class="!mb-0 font-mono"
            :placeholder="
              hasApiKey
                ? $t('INTEGRATION_HUB.TRANSCRIPTION.API_KEY_KEEP')
                : $t('INTEGRATION_HUB.TRANSCRIPTION.API_KEY_PLACEHOLDER')
            "
          />
          <span>{{ $t('INTEGRATION_HUB.TRANSCRIPTION.API_KEY_HINT') }}</span>
        </label>

        <div class="grid gap-4 sm:grid-cols-2">
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.TRANSCRIPTION.LANGUAGE') }}
            <select v-model="form.language" class="!mb-0">
              <option v-for="code in LANGUAGES" :key="code" :value="code">
                {{ languageLabel(code) }}
              </option>
            </select>
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.TRANSCRIPTION.MODEL') }}
            <select v-model="form.model" class="!mb-0">
              <option v-for="model in models" :key="model" :value="model">
                {{ model }}
              </option>
            </select>
          </label>
        </div>

        <div>
          <Button
            type="submit"
            :label="$t('INTEGRATION_HUB.TRANSCRIPTION.SAVE')"
            :is-loading="isSaving"
          />
        </div>
      </form>
    </template>
  </SettingsLayout>
</template>
