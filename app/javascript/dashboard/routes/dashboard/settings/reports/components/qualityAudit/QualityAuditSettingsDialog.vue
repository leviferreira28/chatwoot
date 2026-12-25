<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import QualityAuditAPI from 'dashboard/api/qualityAudit';
import CredentialsAPI from 'dashboard/api/credentials';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import TagMultiSelectComboBox from 'dashboard/components-next/combobox/TagMultiSelectComboBox.vue';

// Relatórios › Auditoria › Configurar (administrators): the audit prompt is the system's; here go
// the AI credential and model, the sample, who is left out, the recipients and the company rules
const emit = defineEmits(['saved']);

const AI_PROVIDERS = [
  'openai',
  'groq',
  'anthropic',
  'gemini',
  'deepseek',
  'openai_compatible',
];

const { t } = useI18n();
const agents = useMapGetter('agents/getAgents');

const dialogRef = ref(null);
const isLoaded = ref(false);
const isSaving = ref(false);
const credentials = ref([]);
const form = ref({});

const aiCredentials = computed(() =>
  credentials.value.filter(item => AI_PROVIDERS.includes(item.provider))
);
const agentOptions = computed(() =>
  agents.value.map(agent => ({ value: agent.id, label: agent.name }))
);
const modelPlaceholder = computed(() => {
  const credential = aiCredentials.value.find(
    item => item.id === Number(form.value.credential_id)
  );
  return (
    credential?.default_model || t('QUALITY_AUDIT.SETTINGS.MODEL_PLACEHOLDER')
  );
});

const open = async () => {
  isLoaded.value = false;
  dialogRef.value?.open();
  try {
    const [{ data: setting }, { data: list }] = await Promise.all([
      QualityAuditAPI.getSetting(),
      CredentialsAPI.get(),
    ]);
    credentials.value = list.payload;
    form.value = {
      ...setting,
      credential_id: setting.credential_id || '',
      ai_model: setting.ai_model || '',
      recipients: setting.recipients || '',
      company_rules: setting.company_rules || '',
    };
    isLoaded.value = true;
  } catch (error) {
    useAlert(t('QUALITY_AUDIT.SETTINGS.LOAD_ERROR'));
    dialogRef.value?.close();
  }
};

const save = async () => {
  isSaving.value = true;
  try {
    await QualityAuditAPI.updateSetting({
      ...form.value,
      credential_id: form.value.credential_id || null,
    });
    useAlert(t('QUALITY_AUDIT.SETTINGS.SAVED'));
    dialogRef.value?.close();
    emit('saved');
  } catch (error) {
    useAlert(
      error.response?.data?.message || t('QUALITY_AUDIT.SETTINGS.SAVE_ERROR')
    );
  } finally {
    isSaving.value = false;
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    width="2xl"
    overflow-y-auto
    :title="$t('QUALITY_AUDIT.SETTINGS.TITLE')"
    :description="$t('QUALITY_AUDIT.SETTINGS.DESCRIPTION')"
    :confirm-button-label="$t('QUALITY_AUDIT.SETTINGS.SAVE')"
    :is-loading="isSaving"
    :disable-confirm-button="!isLoaded"
    @confirm="save"
  >
    <div v-if="isLoaded" class="flex flex-col gap-4">
      <div class="flex items-center justify-between gap-3">
        <span class="flex items-center gap-1 text-body-main text-n-slate-12">
          {{ $t('QUALITY_AUDIT.SETTINGS.ENABLED') }}
          <HelpTip :text="$t('QUALITY_AUDIT.SETTINGS.ENABLED_HELP')" />
        </span>
        <Switch v-model="form.enabled" />
      </div>

      <div class="grid grid-cols-1 gap-3 md:grid-cols-2">
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('QUALITY_AUDIT.SETTINGS.CREDENTIAL') }}
          <select v-model="form.credential_id" class="!mb-0">
            <option value="">
              {{ $t('QUALITY_AUDIT.SETTINGS.CREDENTIAL_NONE') }}
            </option>
            <option
              v-for="credential in aiCredentials"
              :key="credential.id"
              :value="credential.id"
            >
              {{ credential.name }}
            </option>
          </select>
        </label>
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('QUALITY_AUDIT.SETTINGS.MODEL') }}
          <input
            v-model="form.ai_model"
            type="text"
            class="!mb-0"
            :placeholder="modelPlaceholder"
          />
        </label>
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          <span class="flex items-center gap-1">
            {{ $t('QUALITY_AUDIT.SETTINGS.SAMPLE') }}
            <HelpTip :text="$t('QUALITY_AUDIT.SETTINGS.SAMPLE_HELP')" />
          </span>
          <input
            v-model.number="form.sample_size"
            type="number"
            min="1"
            max="100"
            class="!mb-0"
          />
        </label>
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          <span class="flex items-center gap-1">
            {{ $t('QUALITY_AUDIT.SETTINGS.MIN_REPLIES') }}
            <HelpTip :text="$t('QUALITY_AUDIT.SETTINGS.MIN_REPLIES_HELP')" />
          </span>
          <input
            v-model.number="form.min_replies"
            type="number"
            min="1"
            max="50"
            class="!mb-0"
          />
        </label>
      </div>

      <div class="flex flex-col gap-1 text-label-small text-n-slate-11">
        <span class="flex items-center gap-1">
          {{ $t('QUALITY_AUDIT.SETTINGS.EXCLUDED') }}
          <HelpTip :text="$t('QUALITY_AUDIT.SETTINGS.EXCLUDED_HELP')" />
        </span>
        <TagMultiSelectComboBox
          v-model="form.excluded_user_ids"
          :options="agentOptions"
          :placeholder="$t('QUALITY_AUDIT.SETTINGS.EXCLUDED_PLACEHOLDER')"
        />
      </div>

      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        <span class="flex items-center gap-1">
          {{ $t('QUALITY_AUDIT.SETTINGS.RECIPIENTS') }}
          <HelpTip :text="$t('QUALITY_AUDIT.SETTINGS.RECIPIENTS_HELP')" />
        </span>
        <input
          v-model="form.recipients"
          type="text"
          class="!mb-0"
          :placeholder="$t('QUALITY_AUDIT.SETTINGS.RECIPIENTS_PLACEHOLDER')"
        />
      </label>

      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        <span class="flex items-center gap-1">
          {{ $t('QUALITY_AUDIT.SETTINGS.RULES') }}
          <HelpTip :text="$t('QUALITY_AUDIT.SETTINGS.RULES_HELP')" />
        </span>
        <textarea
          v-model="form.company_rules"
          rows="5"
          maxlength="4000"
          class="!mb-0"
          :placeholder="$t('QUALITY_AUDIT.SETTINGS.RULES_PLACEHOLDER')"
        />
      </label>
    </div>
  </Dialog>
</template>
