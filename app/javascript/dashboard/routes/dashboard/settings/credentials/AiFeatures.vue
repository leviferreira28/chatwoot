<script setup>
import { computed, onMounted, reactive, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import CredentialsAPI from 'dashboard/api/credentials';
import AiFeatureSettingsAPI from 'dashboard/api/aiFeatureSettings';
import AssistantAPI from 'dashboard/api/assistant';
import { reloadAssistantStatus } from 'dashboard/composables/useAssistant';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';

// "IA": the credential and model each AI feature uses; a feature without one stays off
const AI_PROVIDERS = [
  'openai',
  'groq',
  'anthropic',
  'gemini',
  'deepseek',
  'openai_compatible',
];
// The kind of model each feature needs; the field only suggests models of that kind
const FEATURE_MODEL_KINDS = {
  template_writer: 'text',
  copilot: 'text',
  media_analysis: 'text',
};
// Media analysis reads images, PDFs and videos, which only Gemini does
const MEDIA_FEATURE = 'media_analysis';
// Gemini reads images, PDFs and videos; OpenAI images and PDFs (videos need a Gemini key)
const MEDIA_PROVIDERS = ['gemini', 'openai'];
const MEDIA_TYPES = ['image', 'pdf', 'video'];
// The assistant also takes its own instructions and a choice of tools
const ASSISTANT_FEATURE = 'copilot';

const { t } = useI18n();

const credentials = ref([]);
const rows = ref([]);
const isLoading = ref(false);
const savingFeature = ref(null);

const aiCredentials = computed(() =>
  credentials.value.filter(item => AI_PROVIDERS.includes(item.provider))
);

const credentialsFor = row =>
  row.feature === MEDIA_FEATURE
    ? aiCredentials.value.filter(item =>
        MEDIA_PROVIDERS.includes(item.provider)
      )
    : aiCredentials.value;

const setMediaType = (row, type, enabled) => {
  row.media_types = enabled
    ? [...row.media_types, type]
    : row.media_types.filter(item => item !== type);
};

const credentialLabel = credential =>
  credential.global
    ? t('AI_FEATURES.GLOBAL_OPTION', { name: credential.name })
    : credential.name;

const defaultModelOf = credentialId =>
  credentials.value.find(item => item.id === Number(credentialId))
    ?.default_model || '';
const modelPlaceholder = credentialId =>
  defaultModelOf(credentialId)
    ? t('AI_FEATURES.MODEL_DEFAULT', { model: defaultModelOf(credentialId) })
    : '';

// The reserve credential: the main one's choices, minus the main one
// Media analysis with no Gemini key (main or reserve): videos are not described
const videoWithoutGemini = row => {
  const ids = [row.credential_id, row.fallback_credential_id].map(Number);
  const chosen = aiCredentials.value.filter(item => ids.includes(item.id));
  return (
    row.media_types.includes('video') &&
    chosen.length > 0 &&
    !chosen.some(item => item.provider === 'gemini')
  );
};

const reserveCredentialsFor = row =>
  credentialsFor(row).filter(item => item.id !== Number(row.credential_id));

const failureTime = failure =>
  new Date(failure.at).toLocaleString('pt-BR', {
    dateStyle: 'short',
    timeStyle: 'short',
  });

// Models of each credential, asked once to its service, for the model field suggestions
const modelsByCredential = reactive({});
const loadModels = async credentialId => {
  if (!credentialId || modelsByCredential[credentialId]) return;
  modelsByCredential[credentialId] = [];
  try {
    const { data } = await CredentialsAPI.models(credentialId);
    modelsByCredential[credentialId] = data.payload;
  } catch (error) {
    modelsByCredential[credentialId] = [];
  }
};
const modelsOf = (row, credentialId = row.credential_id) =>
  (modelsByCredential[credentialId] || []).filter(
    model => model.kind === (FEATURE_MODEL_KINDS[row.feature] || 'text')
  );

// Tools the assistant can use; listed only once the assistant has a credential
const assistantTools = ref([]);
const loadAssistantTools = async () => {
  const row = rows.value.find(item => item.feature === ASSISTANT_FEATURE);
  if (!row?.credential_id) return;
  try {
    const { data } = await AssistantAPI.tools();
    assistantTools.value = data.payload;
  } catch (error) {
    assistantTools.value = [];
  }
};

const isToolOn = (row, name) => !row.disabled_tools.includes(name);
const setTool = (row, name, enabled) => {
  row.disabled_tools = enabled
    ? row.disabled_tools.filter(item => item !== name)
    : [...row.disabled_tools, name];
};

const load = async () => {
  isLoading.value = true;
  try {
    const [credentialResponse, settingsResponse] = await Promise.all([
      CredentialsAPI.get(),
      AiFeatureSettingsAPI.get(),
    ]);
    credentials.value = credentialResponse.data.payload;
    rows.value = settingsResponse.data.payload.map(row => ({
      ...row,
      credential_id: row.credential_id || '',
      model: row.model || '',
      instructions: row.instructions || '',
      assistant_name: row.assistant_name || '',
      disabled_tools: row.disabled_tools || [],
      media_types: row.media_types || MEDIA_TYPES,
      fallback_credential_id: row.fallback_credential_id || '',
      fallback_model: row.fallback_model || '',
    }));
    rows.value.forEach(row => {
      loadModels(row.credential_id);
      loadModels(row.fallback_credential_id);
    });
    loadAssistantTools();
  } finally {
    isLoading.value = false;
  }
};

const save = async row => {
  savingFeature.value = row.feature;
  try {
    if (row.credential_id) {
      await AiFeatureSettingsAPI.update(row.feature, {
        ai_feature_setting: {
          credential_id: row.credential_id,
          model: row.model.trim(),
          fallback_credential_id: row.fallback_credential_id,
          fallback_model: row.fallback_model.trim(),
          ...(row.feature === MEDIA_FEATURE
            ? { media_types: row.media_types }
            : {}),
          ...(row.feature === ASSISTANT_FEATURE
            ? {
                instructions: row.instructions,
                disabled_tools: row.disabled_tools,
                assistant_name: row.assistant_name.trim(),
              }
            : {}),
        },
      });
    } else {
      await AiFeatureSettingsAPI.delete(row.feature);
    }
    row.last_failure = null;
    useAlert(t('AI_FEATURES.SAVED'));
    if (row.feature === ASSISTANT_FEATURE) {
      loadAssistantTools();
      reloadAssistantStatus();
    }
  } catch (error) {
    useAlert(
      error?.response?.data?.error ||
        error?.response?.data?.message ||
        t('AI_FEATURES.ERROR')
    );
  } finally {
    savingFeature.value = null;
  }
};

onMounted(load);
</script>

<template>
  <SettingsLayout :is-loading="isLoading" :no-records-found="false">
    <template #header>
      <BaseSettingsHeader
        :title="$t('AI_FEATURES.TITLE')"
        :description="$t('AI_FEATURES.DESCRIPTION')"
      />
    </template>
    <template #body>
      <div class="flex flex-col gap-3">
        <p
          v-if="!aiCredentials.length"
          class="mb-0 px-3 py-2 rounded-lg bg-n-amber-2 text-body-main text-n-amber-11"
        >
          {{ $t('AI_FEATURES.NO_CREDENTIALS') }}
        </p>
        <div
          v-for="row in rows"
          :key="row.feature"
          class="flex flex-col gap-3 p-4 rounded-xl outline outline-1 outline-n-weak bg-n-solid-1"
        >
          <div class="flex flex-col gap-0.5">
            <span class="text-body-main font-medium text-n-slate-12">
              {{ $t(`AI_FEATURES.FEATURES.${row.feature}.TITLE`) }}
            </span>
            <span class="text-label-small text-n-slate-11">
              {{ $t(`AI_FEATURES.FEATURES.${row.feature}.DESCRIPTION`) }}
            </span>
          </div>
          <div
            class="grid grid-cols-1 md:grid-cols-[1fr_1fr_auto] items-end gap-3"
          >
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('AI_FEATURES.CREDENTIAL') }}
              <select
                v-model="row.credential_id"
                class="!mb-0"
                @change="loadModels(row.credential_id)"
              >
                <option value="">{{ $t('AI_FEATURES.OFF') }}</option>
                <option
                  v-for="credential in credentialsFor(row)"
                  :key="credential.id"
                  :value="credential.id"
                >
                  {{ credentialLabel(credential) }}
                </option>
              </select>
            </label>
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('AI_FEATURES.MODEL') }}
              <input
                v-model="row.model"
                type="text"
                :list="`models-${row.feature}`"
                class="!mb-0"
                :disabled="!row.credential_id"
                :placeholder="modelPlaceholder(row.credential_id)"
              />
              <datalist :id="`models-${row.feature}`">
                <option
                  v-for="model in modelsOf(row)"
                  :key="model.id"
                  :value="model.id"
                />
              </datalist>
            </label>
            <Button
              :label="$t('AI_FEATURES.SAVE')"
              :is-loading="savingFeature === row.feature"
              sm
              @click="save(row)"
            />
          </div>
          <div
            v-if="row.credential_id"
            class="grid grid-cols-1 md:grid-cols-[1fr_1fr_auto] items-end gap-3"
          >
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              <span class="flex items-center gap-1">
                {{ $t('AI_FEATURES.RESERVE') }}
                <span
                  v-tooltip.top="$t('AI_FEATURES.RESERVE_HELP')"
                  class="i-lucide-circle-help size-3.5 text-n-slate-10"
                />
              </span>
              <select
                v-model="row.fallback_credential_id"
                class="!mb-0"
                @change="loadModels(row.fallback_credential_id)"
              >
                <option value="">{{ $t('AI_FEATURES.NO_RESERVE') }}</option>
                <option
                  v-for="credential in reserveCredentialsFor(row)"
                  :key="credential.id"
                  :value="credential.id"
                >
                  {{ credentialLabel(credential) }}
                </option>
              </select>
            </label>
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('AI_FEATURES.RESERVE_MODEL') }}
              <input
                v-model="row.fallback_model"
                type="text"
                :list="`reserve-models-${row.feature}`"
                class="!mb-0"
                :disabled="!row.fallback_credential_id"
                :placeholder="modelPlaceholder(row.fallback_credential_id)"
              />
              <datalist :id="`reserve-models-${row.feature}`">
                <option
                  v-for="model in modelsOf(row, row.fallback_credential_id)"
                  :key="model.id"
                  :value="model.id"
                />
              </datalist>
            </label>
          </div>
          <p
            v-if="row.last_failure"
            class="mb-0 px-3 py-2 rounded-lg bg-n-amber-2 text-label-small text-n-amber-11"
          >
            {{
              $t(
                row.last_failure.reserve
                  ? 'AI_FEATURES.FAILURE_RESERVE'
                  : 'AI_FEATURES.FAILURE_NO_RESERVE',
                {
                  time: failureTime(row.last_failure),
                  model: row.last_failure.model,
                  error: row.last_failure.error,
                }
              )
            }}
          </p>
          <div
            v-if="row.feature === MEDIA_FEATURE && row.credential_id"
            class="flex flex-wrap gap-4"
          >
            <label
              v-for="type in MEDIA_TYPES"
              :key="type"
              class="flex items-center gap-2 text-label text-n-slate-12"
            >
              <Switch
                :model-value="row.media_types.includes(type)"
                @update:model-value="setMediaType(row, type, $event)"
              />
              {{ $t(`AI_FEATURES.MEDIA_TYPES.${type}`) }}
            </label>
          </div>
          <p
            v-if="row.feature === MEDIA_FEATURE && videoWithoutGemini(row)"
            class="mb-0 px-3 py-2 rounded-lg bg-n-amber-2 text-label-small text-n-amber-11"
          >
            {{ $t('AI_FEATURES.VIDEO_NEEDS_GEMINI') }}
          </p>
          <template
            v-if="row.feature === ASSISTANT_FEATURE && row.credential_id"
          >
            <div class="flex flex-wrap items-end gap-4">
              <label
                class="flex flex-col flex-1 min-w-[12rem] gap-1 text-label-small text-n-slate-11"
              >
                {{ $t('AI_FEATURES.ASSISTANT.NAME') }}
                <input
                  v-model="row.assistant_name"
                  type="text"
                  maxlength="40"
                  class="!mb-0"
                  :placeholder="$t('AI_FEATURES.ASSISTANT.NAME_PLACEHOLDER')"
                />
              </label>
            </div>
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('AI_FEATURES.ASSISTANT.INSTRUCTIONS') }}
              <textarea
                v-model="row.instructions"
                rows="5"
                class="!mb-0"
                :placeholder="
                  $t('AI_FEATURES.ASSISTANT.INSTRUCTIONS_PLACEHOLDER')
                "
              />
            </label>
            <div v-if="assistantTools.length" class="flex flex-col gap-2">
              <span class="text-label-small text-n-slate-11">
                {{ $t('AI_FEATURES.ASSISTANT.TOOLS') }}
              </span>
              <div class="grid grid-cols-1 md:grid-cols-2 gap-2">
                <label
                  v-for="tool in assistantTools"
                  :key="tool.name"
                  class="flex items-start gap-2"
                >
                  <Switch
                    :model-value="isToolOn(row, tool.name)"
                    @update:model-value="setTool(row, tool.name, $event)"
                  />
                  <span class="flex flex-col min-w-0">
                    <span
                      class="flex items-center gap-1 text-label text-n-slate-12"
                    >
                      {{ tool.name }}
                      <span
                        v-if="tool.action"
                        class="px-1 rounded bg-n-amber-3 text-label-small text-n-amber-11"
                      >
                        {{ $t('AI_FEATURES.ASSISTANT.ACTION') }}
                      </span>
                    </span>
                    <span class="text-label-small text-n-slate-11 line-clamp-2">
                      {{ tool.description }}
                    </span>
                  </span>
                </label>
              </div>
              <span class="text-label-small text-n-slate-10">
                {{ $t('AI_FEATURES.ASSISTANT.TOOLS_HELP') }}
              </span>
            </div>
          </template>
        </div>
      </div>
    </template>
  </SettingsLayout>
</template>
