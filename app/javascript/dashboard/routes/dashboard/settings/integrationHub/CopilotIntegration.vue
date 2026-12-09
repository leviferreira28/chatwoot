<script setup>
import { onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import CopilotSettingAPI from 'dashboard/api/copilotSetting';
import { useCopilotSetting } from 'dashboard/composables/useCopilotSetting';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';

// The account's copilot: OpenAI key, suggestions that appear by themselves above the
// reply box, and extra instructions for them. Rewrite and summaries use the same key.
const { t } = useI18n();
const { loadCopilotSetting } = useCopilotSetting();

const isLoading = ref(true);
const isSaving = ref(false);
const hasApiKey = ref(false);
const form = ref({
  enabled: true,
  api_key: '',
  auto_suggestions: true,
  custom_prompt: '',
});

const fillForm = data => {
  hasApiKey.value = data.has_api_key;
  form.value = {
    enabled: data.enabled,
    api_key: '',
    auto_suggestions: data.has_api_key ? data.auto_suggestions : true,
    custom_prompt: data.custom_prompt || '',
  };
};

const save = async () => {
  isSaving.value = true;
  try {
    const response = await CopilotSettingAPI.save(form.value);
    fillForm(response.data);
    loadCopilotSetting({ force: true });
    useAlert(t('INTEGRATION_HUB.COPILOT.SAVED'));
  } catch (error) {
    useAlert(
      error?.response?.data?.message || t('INTEGRATION_HUB.COPILOT.SAVE_ERROR')
    );
  } finally {
    isSaving.value = false;
  }
};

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
          {{ $t('INTEGRATION_HUB.COPILOT.API_KEY') }}
          <input
            v-model.trim="form.api_key"
            type="password"
            autocomplete="new-password"
            class="!mb-0 font-mono"
            :placeholder="
              hasApiKey
                ? $t('INTEGRATION_HUB.COPILOT.API_KEY_KEEP')
                : $t('INTEGRATION_HUB.COPILOT.API_KEY_PLACEHOLDER')
            "
          />
        </label>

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
    </template>
  </SettingsLayout>
</template>
