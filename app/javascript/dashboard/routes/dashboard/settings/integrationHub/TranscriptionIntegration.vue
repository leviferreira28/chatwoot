<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import TranscriptionSettingAPI from 'dashboard/api/transcriptionSetting';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import IntegrationRemoval from 'dashboard/components-next/integration/IntegrationRemoval.vue';

// Audio transcription with the service the account picks (GroqCloud, OpenAI, ElevenLabs
// or a server compatible with OpenAI): the text shows under each audio of the customer,
// of the agents, or both
const { t } = useI18n();

const LANGUAGES = ['pt', 'en', 'es', ''];
const COMPATIBLE = 'openai_compatible';

const isLoading = ref(true);
const isSaving = ref(false);
const hasApiKey = ref(false);
const savedProvider = ref('groq');
const modelsByProvider = ref({});
const form = ref({
  enabled: false,
  transcribe_incoming: true,
  transcribe_outgoing: false,
  api_key: '',
  language: 'pt',
  provider: 'groq',
  base_url: '',
  model: 'whisper-large-v3',
});

const providers = computed(() => Object.keys(modelsByProvider.value));
const models = computed(
  () => modelsByProvider.value[form.value.provider] || []
);
const isCompatible = computed(() => form.value.provider === COMPATIBLE);
// The saved key belongs to the saved service; another service needs its own key
const keepsKey = computed(
  () => hasApiKey.value && form.value.provider === savedProvider.value
);
const providerKey = computed(() => form.value.provider.toUpperCase());

const changeProvider = () => {
  form.value.model = models.value[0] || '';
};

const languageLabel = code =>
  code
    ? t(`INTEGRATION_HUB.TRANSCRIPTION.LANGUAGES.${code.toUpperCase()}`)
    : t('INTEGRATION_HUB.TRANSCRIPTION.LANGUAGES.AUTO');

const fillForm = data => {
  hasApiKey.value = data.has_api_key;
  savedProvider.value = data.provider;
  modelsByProvider.value = data.models;
  form.value = {
    enabled: data.enabled,
    transcribe_incoming: data.transcribe_incoming,
    transcribe_outgoing: data.transcribe_outgoing,
    api_key: '',
    language: data.language,
    provider: data.provider,
    base_url: data.base_url || '',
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

const load = async () => {
  const response = await TranscriptionSettingAPI.show();
  fillForm(response.data);
};

const removeSetting = () => TranscriptionSettingAPI.remove();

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
          {{ $t('INTEGRATION_HUB.TRANSCRIPTION.PROVIDER') }}
          <select
            v-model="form.provider"
            class="!mb-0"
            @change="changeProvider"
          >
            <option v-for="name in providers" :key="name" :value="name">
              {{
                $t(
                  `INTEGRATION_HUB.TRANSCRIPTION.PROVIDERS.${name.toUpperCase()}.NAME`
                )
              }}
            </option>
          </select>
        </label>

        <label
          v-if="isCompatible"
          class="flex flex-col gap-1 text-label-small text-n-slate-11"
        >
          {{ $t('INTEGRATION_HUB.TRANSCRIPTION.BASE_URL') }}
          <input
            v-model.trim="form.base_url"
            type="url"
            class="!mb-0 font-mono"
            :placeholder="
              $t('INTEGRATION_HUB.TRANSCRIPTION.BASE_URL_PLACEHOLDER')
            "
          />
          <span>{{ $t('INTEGRATION_HUB.TRANSCRIPTION.BASE_URL_HINT') }}</span>
        </label>

        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('INTEGRATION_HUB.TRANSCRIPTION.API_KEY') }}
          <input
            v-model.trim="form.api_key"
            type="password"
            autocomplete="new-password"
            class="!mb-0 font-mono"
            :placeholder="
              keepsKey
                ? $t('INTEGRATION_HUB.TRANSCRIPTION.API_KEY_KEEP')
                : $t('INTEGRATION_HUB.TRANSCRIPTION.API_KEY_PLACEHOLDER')
            "
          />
          <span>
            {{
              $t(
                `INTEGRATION_HUB.TRANSCRIPTION.PROVIDERS.${providerKey}.KEY_HINT`
              )
            }}
          </span>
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
            <input
              v-if="isCompatible"
              v-model.trim="form.model"
              class="!mb-0 font-mono"
              :placeholder="
                $t('INTEGRATION_HUB.TRANSCRIPTION.MODEL_PLACEHOLDER')
              "
            />
            <select v-else v-model="form.model" class="!mb-0">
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
      <IntegrationRemoval
        v-if="hasApiKey"
        :impact="$t('INTEGRATION_REMOVAL.IMPACT.TRANSCRIPTION')"
        :remove="removeSetting"
        @removed="load"
      />
    </template>
  </SettingsLayout>
</template>
