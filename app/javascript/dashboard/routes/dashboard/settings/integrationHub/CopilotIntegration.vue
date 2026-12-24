<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import CopilotSettingAPI from 'dashboard/api/copilotSetting';
import { useCopilotSetting } from 'dashboard/composables/useCopilotSetting';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import IntegrationRemoval from 'dashboard/components-next/integration/IntegrationRemoval.vue';
import {
  COPILOT_PROVIDERS,
  DEFAULT_COPILOT_PROVIDER,
  copilotProvider,
} from 'dashboard/helper/copilotProviders';

// The account's copilot: AI provider and key, suggestions that appear by themselves above the
// reply box, and extra instructions for them. Rewrite and summaries use the same key.
const { t } = useI18n();
const { loadCopilotSetting } = useCopilotSetting();

const isLoading = ref(true);
const isSaving = ref(false);
const hasApiKey = ref(false);
const savedEngine = ref({ provider: DEFAULT_COPILOT_PROVIDER, api_base: '' });
const form = ref({
  enabled: true,
  provider: DEFAULT_COPILOT_PROVIDER,
  api_key: '',
  api_base: '',
  model: '',
  max_tokens: null,
  auto_suggestions: true,
  custom_prompt: '',
});

const provider = computed(() => copilotProvider(form.value.provider));
// A saved key belongs to one provider and address, so changing them asks for a new key
const needsNewKey = computed(
  () =>
    hasApiKey.value &&
    (form.value.provider !== savedEngine.value.provider ||
      form.value.api_base.trim() !== savedEngine.value.api_base)
);

const fillForm = data => {
  hasApiKey.value = data.has_api_key;
  savedEngine.value = {
    provider: data.provider || DEFAULT_COPILOT_PROVIDER,
    api_base: data.api_base || '',
  };
  form.value = {
    enabled: data.enabled,
    provider: savedEngine.value.provider,
    api_key: '',
    api_base: savedEngine.value.api_base,
    model: data.model || '',
    max_tokens: data.max_tokens || null,
    auto_suggestions: data.has_api_key ? data.auto_suggestions : true,
    custom_prompt: data.custom_prompt || '',
  };
};

const save = async () => {
  if (needsNewKey.value && !form.value.api_key) {
    useAlert(t('INTEGRATION_HUB.COPILOT.KEY_REQUIRED'));
    return;
  }
  isSaving.value = true;
  try {
    const response = await CopilotSettingAPI.save(form.value);
    fillForm(response.data);
    loadCopilotSetting({ force: true });
    useAlert(t('INTEGRATION_HUB.COPILOT.SAVED'));
  } catch (error) {
    useAlert(
      error?.response?.data?.error ||
        error?.response?.data?.message ||
        t('INTEGRATION_HUB.COPILOT.SAVE_ERROR')
    );
  } finally {
    isSaving.value = false;
  }
};

const load = async () => {
  const response = await CopilotSettingAPI.show();
  fillForm(response.data);
  loadCopilotSetting({ force: true });
};

const removeSetting = () => CopilotSettingAPI.remove();

onMounted(async () => {
  try {
    const response = await CopilotSettingAPI.show();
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
        :title="$t('INTEGRATION_HUB.COPILOT.TITLE')"
        :description="$t('INTEGRATION_HUB.COPILOT.PAGE_DESCRIPTION')"
        :back-button-label="$t('INTEGRATION_HUB.BACK')"
        feature-name="integrations"
      />
    </template>
    <template #body>
      <form class="flex flex-col gap-6 max-w-2xl" @submit.prevent="save">
        <label class="flex items-center gap-3 text-body-main text-n-slate-12">
          <Switch v-model="form.enabled" />
          {{ $t('INTEGRATION_HUB.COPILOT.ENABLED') }}
        </label>

        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('INTEGRATION_HUB.COPILOT.PROVIDER') }}
          <select v-model="form.provider" class="!mb-0">
            <option
              v-for="(option, key) in COPILOT_PROVIDERS"
              :key="key"
              :value="key"
            >
              {{ option.label }}
            </option>
          </select>
          <span>{{ $t('INTEGRATION_HUB.COPILOT.PROVIDER_HINT') }}</span>
        </label>

        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('INTEGRATION_HUB.COPILOT.API_KEY') }}
          <input
            v-model.trim="form.api_key"
            type="password"
            autocomplete="new-password"
            class="!mb-0 font-mono"
            :placeholder="
              hasApiKey && !needsNewKey
                ? $t('INTEGRATION_HUB.COPILOT.API_KEY_KEEP')
                : provider.keyHint
            "
          />
          <span v-if="needsNewKey" class="text-n-amber-11">
            {{ $t('INTEGRATION_HUB.COPILOT.KEY_REQUIRED') }}
          </span>
        </label>

        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('INTEGRATION_HUB.COPILOT.API_BASE') }}
          <input
            v-model.trim="form.api_base"
            type="url"
            class="!mb-0 font-mono"
            :placeholder="provider.base"
          />
          <span>{{ $t('INTEGRATION_HUB.COPILOT.API_BASE_HINT') }}</span>
        </label>

        <div class="grid gap-4 sm:grid-cols-2">
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.COPILOT.MODEL') }}
            <input
              v-model.trim="form.model"
              type="text"
              class="!mb-0 font-mono"
              :placeholder="provider.model"
            />
            <span>{{ $t('INTEGRATION_HUB.COPILOT.MODEL_HINT') }}</span>
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.COPILOT.MAX_TOKENS') }}
            <input
              v-model.number="form.max_tokens"
              type="number"
              min="1"
              class="!mb-0"
              :placeholder="
                $t('INTEGRATION_HUB.COPILOT.MAX_TOKENS_PLACEHOLDER')
              "
            />
            <span>{{ $t('INTEGRATION_HUB.COPILOT.MAX_TOKENS_HINT') }}</span>
          </label>
        </div>

        <label class="flex items-start gap-3 text-body-main text-n-slate-12">
          <Switch v-model="form.auto_suggestions" />
          <span class="flex flex-col">
            {{ $t('INTEGRATION_HUB.COPILOT.AUTO_SUGGESTIONS') }}
            <span class="text-label-small text-n-slate-11">
              {{ $t('INTEGRATION_HUB.COPILOT.AUTO_SUGGESTIONS_HINT') }}
            </span>
          </span>
        </label>

        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('INTEGRATION_HUB.COPILOT.CUSTOM_PROMPT') }}
          <textarea
            v-model="form.custom_prompt"
            rows="5"
            class="!mb-0"
            :placeholder="
              $t('INTEGRATION_HUB.COPILOT.CUSTOM_PROMPT_PLACEHOLDER')
            "
          />
        </label>

        <div>
          <Button
            type="submit"
            :label="$t('INTEGRATION_HUB.COPILOT.SAVE')"
            :is-loading="isSaving"
          />
        </div>
        <p class="text-body-main text-n-slate-11">
          {{ $t('INTEGRATION_HUB.COPILOT.USAGE_HINT') }}
        </p>
      </form>
      <IntegrationRemoval
        v-if="hasApiKey"
        :impact="$t('INTEGRATION_REMOVAL.IMPACT.COPILOT')"
        :remove="removeSetting"
        @removed="load"
      />
    </template>
  </SettingsLayout>
</template>
