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
  'openai_compatible',
];
// The kind of model each feature needs; the field only suggests models of that kind
const FEATURE_MODEL_KINDS = { template_writer: 'text', copilot: 'text' };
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

const credentialLabel = credential =>
  credential.global
    ? t('AI_FEATURES.GLOBAL_OPTION', { name: credential.name })
    : credential.name;

const defaultModelOf = row =>
  credentials.value.find(item => item.id === Number(row.credential_id))
    ?.default_model || '';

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
const modelsOf = row =>
  (modelsByCredential[row.credential_id] || []).filter(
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

// The mascot's picture: sent as soon as it is picked (the assistant must be linked first)
const uploadingAvatar = ref(false);
const changeAvatar = async (row, file) => {
  uploadingAvatar.value = true;
  try {
    const { data } = await AiFeatureSettingsAPI.uploadAvatar(row.feature, file);
    row.avatar_url = data.avatar_url || '';
    reloadAssistantStatus();
  } catch (error) {
    useAlert(error?.response?.data?.message || t('AI_FEATURES.ERROR'));
  } finally {
    uploadingAvatar.value = false;
  }
};
const onAvatarPicked = (row, event) => {
  const [file] = event.target.files;
  event.target.value = '';
  if (file) changeAvatar(row, file);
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
      avatar_url: row.avatar_url || '',
      disabled_tools: row.disabled_tools || [],
    }));
    rows.value.forEach(row => loadModels(row.credential_id));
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
    useAlert(t('AI_FEATURES.SAVED'));
    if (row.feature === ASSISTANT_FEATURE) {
      loadAssistantTools();
      reloadAssistantStatus();
    }
  } catch (error) {
    useAlert(error?.response?.data?.message || t('AI_FEATURES.ERROR'));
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
                  v-for="credential in aiCredentials"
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
                :placeholder="
                  defaultModelOf(row)
                    ? $t('AI_FEATURES.MODEL_DEFAULT', {
                        model: defaultModelOf(row),
                      })
                    : ''
                "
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
          <template
            v-if="row.feature === ASSISTANT_FEATURE && row.credential_id"
          >
            <div class="flex flex-wrap items-end gap-4">
              <div class="flex items-center gap-3">
                <img
                  v-if="row.avatar_url"
                  :src="row.avatar_url"
                  alt=""
                  class="size-16 object-contain rounded-lg bg-n-alpha-1"
                />
                <span
                  v-else
                  class="grid place-content-center size-16 rounded-lg bg-n-iris-3 text-n-iris-11"
                >
                  <span class="i-lucide-sparkles size-6" />
                </span>
                <div class="flex flex-col gap-1">
                  <label
                    class="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg bg-n-alpha-2 hover:bg-n-alpha-3 text-label-small text-n-slate-12 cursor-pointer"
                  >
                    <span
                      class="size-3.5"
                      :class="
                        uploadingAvatar
                          ? 'i-lucide-loader-circle animate-spin'
                          : 'i-lucide-image-up'
                      "
                    />
                    {{ $t('AI_FEATURES.ASSISTANT.AVATAR') }}
                    <input
                      type="file"
                      accept="image/png,image/jpeg,image/webp,image/gif"
                      class="hidden"
                      @change="onAvatarPicked(row, $event)"
                    />
                  </label>
                  <button
                    v-if="row.avatar_url"
                    type="button"
                    class="text-start text-label-small text-n-ruby-11 hover:underline"
                    @click="changeAvatar(row, null)"
                  >
                    {{ $t('AI_FEATURES.ASSISTANT.REMOVE_AVATAR') }}
                  </button>
                  <span class="text-label-small text-n-slate-10">
                    {{ $t('AI_FEATURES.ASSISTANT.AVATAR_HELP') }}
                  </span>
                </div>
              </div>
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
