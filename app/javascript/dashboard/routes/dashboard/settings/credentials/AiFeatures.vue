<script setup>
import { computed, onMounted, reactive, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import CredentialsAPI from 'dashboard/api/credentials';
import AiFeatureSettingsAPI from 'dashboard/api/aiFeatureSettings';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';

// "IA": the credential and model each AI feature uses; a feature without one stays off
const AI_PROVIDERS = ['openai', 'groq', 'anthropic', 'openai_compatible'];
// The kind of model each feature needs; the field only suggests models of that kind
const FEATURE_MODEL_KINDS = { template_writer: 'text', copilot: 'text' };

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
    }));
    rows.value.forEach(row => loadModels(row.credential_id));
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
        },
      });
    } else {
      await AiFeatureSettingsAPI.delete(row.feature);
    }
    useAlert(t('AI_FEATURES.SAVED'));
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
        </div>
      </div>
    </template>
  </SettingsLayout>
</template>
