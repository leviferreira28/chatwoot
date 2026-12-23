<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import CredentialsAPI from 'dashboard/api/credentials';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';

// "Credenciais": the account's API keys (AI services), and the global ones the Super Admin
// shared with it, read only. A saved key only shows masked; blank on edit keeps it.
const PROVIDERS = [
  'openai',
  'groq',
  'anthropic',
  'gemini',
  'deepseek',
  'openai_compatible',
  'zapsign',
];
const COMPATIBLE = 'openai_compatible';
// Keys that are not AI services: no model to choose
const NO_MODEL_PROVIDERS = ['zapsign'];

const { t } = useI18n();

const credentials = ref([]);
const isLoading = ref(false);
const isSaving = ref(false);
const testingId = ref(null);
const dialogRef = ref(null);
const editing = ref(null);
const form = ref({});

const providerLabel = provider => t(`CREDENTIALS.PROVIDERS.${provider}`);
// Every model the key reaches, with its kind (text, transcription, speech, image…)
const kindLabel = model =>
  `${model.id} · ${t(`CREDENTIALS.MODEL_KINDS.${model.kind}`)}`;
const isCompatible = computed(() => form.value.provider === COMPATIBLE);
const usesModels = computed(
  () => !NO_MODEL_PROVIDERS.includes(form.value.provider)
);
const canSave = computed(
  () =>
    form.value.name?.trim() &&
    form.value.provider &&
    (editing.value || form.value.api_key?.trim()) &&
    (!isCompatible.value || form.value.base_url?.trim())
);

// Models the service offers for the key in the form: asked when the service or the key
// changes, shown as suggestions while the field still takes any name
const models = ref([]);
const modelsError = ref('');
const isLoadingModels = ref(false);
const loadModels = async () => {
  const hasKey = form.value.api_key?.trim() || editing.value;
  if (!form.value.provider || !hasKey || !usesModels.value) return;
  if (isCompatible.value && !form.value.base_url?.trim()) return;
  isLoadingModels.value = true;
  modelsError.value = '';
  try {
    const { data } = await CredentialsAPI.previewModels({
      id: editing.value?.id,
      provider: form.value.provider,
      apiKey: form.value.api_key?.trim(),
      baseUrl: isCompatible.value ? form.value.base_url.trim() : '',
    });
    models.value = data.payload;
    modelsError.value = data.error || '';
  } catch (error) {
    models.value = [];
    modelsError.value = t('CREDENTIALS.MODELS_ERROR');
  } finally {
    isLoadingModels.value = false;
  }
};
watch(
  () => form.value.provider,
  () => {
    models.value = [];
    loadModels();
  }
);

const load = async () => {
  isLoading.value = true;
  try {
    const { data } = await CredentialsAPI.get();
    credentials.value = data.payload;
  } finally {
    isLoading.value = false;
  }
};

const openForm = credential => {
  editing.value = credential;
  form.value = credential
    ? { ...credential, api_key: '' }
    : {
        name: '',
        provider: 'openai',
        api_key: '',
        base_url: '',
        default_model: '',
      };
  models.value = [];
  modelsError.value = '';
  dialogRef.value.open();
  if (credential) loadModels();
};

const save = async () => {
  if (!canSave.value) return;
  isSaving.value = true;
  const payload = {
    credential: {
      name: form.value.name.trim(),
      provider: form.value.provider,
      api_key: form.value.api_key.trim(),
      base_url: isCompatible.value ? form.value.base_url.trim() : '',
      default_model: form.value.default_model?.trim() || '',
    },
  };
  try {
    if (editing.value) {
      await CredentialsAPI.update(editing.value.id, payload);
    } else {
      await CredentialsAPI.create(payload);
    }
    dialogRef.value.close();
    useAlert(t('CREDENTIALS.SAVED'));
    load();
  } catch (error) {
    useAlert(
      error?.response?.data?.error ||
        error?.response?.data?.message ||
        t('CREDENTIALS.ERROR')
    );
  } finally {
    isSaving.value = false;
  }
};

const remove = async credential => {
  try {
    await CredentialsAPI.delete(credential.id);
    useAlert(t('CREDENTIALS.REMOVED'));
    load();
  } catch (error) {
    useAlert(t('CREDENTIALS.ERROR'));
  }
};

const test = async credential => {
  testingId.value = credential.id;
  try {
    const { data } = await CredentialsAPI.test(credential.id);
    useAlert(
      data.ok
        ? t('CREDENTIALS.TEST_OK')
        : t('CREDENTIALS.TEST_FAILED', { error: data.error })
    );
  } catch (error) {
    useAlert(t('CREDENTIALS.ERROR'));
  } finally {
    testingId.value = null;
  }
};

onMounted(load);
</script>

<template>
  <SettingsLayout :is-loading="isLoading" :no-records-found="false">
    <template #header>
      <BaseSettingsHeader
        :title="$t('CREDENTIALS.TITLE')"
        :description="$t('CREDENTIALS.DESCRIPTION')"
      >
        <template #actions>
          <Button
            :label="$t('CREDENTIALS.NEW')"
            icon="i-lucide-plus"
            @click="openForm(null)"
          />
        </template>
      </BaseSettingsHeader>
    </template>
    <template #body>
      <div class="flex flex-col gap-3">
        <p
          v-if="!credentials.length"
          class="mb-0 text-body-main text-n-slate-11 text-center py-8"
        >
          {{ $t('CREDENTIALS.EMPTY') }}
        </p>
        <div
          v-for="credential in credentials"
          :key="credential.id"
          class="flex items-center gap-3 p-4 rounded-xl outline outline-1 outline-n-weak bg-n-solid-1"
        >
          <span class="i-lucide-key-round size-5 text-n-slate-11" />
          <div class="flex flex-col min-w-0">
            <span class="flex items-center gap-2">
              <span class="text-body-main font-medium text-n-slate-12">
                {{ credential.name }}
              </span>
              <span
                v-if="credential.global"
                class="px-1.5 py-0.5 rounded bg-n-iris-3 text-n-iris-11 text-xxs"
              >
                {{ $t('CREDENTIALS.GLOBAL') }}
              </span>
            </span>
            <span class="text-label-small text-n-slate-11 truncate">
              {{
                $t('CREDENTIALS.SUMMARY', {
                  provider: providerLabel(credential.provider),
                  key: credential.masked_key,
                  model: credential.default_model || '—',
                })
              }}
            </span>
          </div>
          <div class="flex gap-1 ms-auto">
            <Button
              :label="$t('CREDENTIALS.TEST')"
              icon="i-lucide-plug-zap"
              :is-loading="testingId === credential.id"
              slate
              faded
              xs
              @click="test(credential)"
            />
            <template v-if="!credential.global">
              <Button
                v-tooltip.top="$t('CREDENTIALS.EDIT')"
                icon="i-lucide-pen"
                slate
                faded
                xs
                @click="openForm(credential)"
              />
              <Button
                v-tooltip.top="$t('CREDENTIALS.REMOVE')"
                icon="i-lucide-trash-2"
                ruby
                faded
                xs
                @click="remove(credential)"
              />
            </template>
          </div>
        </div>
      </div>
      <Dialog
        ref="dialogRef"
        :title="editing ? $t('CREDENTIALS.EDIT') : $t('CREDENTIALS.NEW')"
        :confirm-button-label="$t('CREDENTIALS.SAVE')"
        :disable-confirm-button="!canSave"
        :is-loading="isSaving"
        @confirm="save"
      >
        <div class="flex flex-col gap-3">
          <label class="flex flex-col gap-1">
            {{ $t('CREDENTIALS.FIELDS.NAME') }}
            <input v-model="form.name" type="text" class="!mb-0" />
          </label>
          <label class="flex flex-col gap-1">
            {{ $t('CREDENTIALS.FIELDS.PROVIDER') }}
            <select v-model="form.provider" class="!mb-0">
              <option
                v-for="provider in PROVIDERS"
                :key="provider"
                :value="provider"
              >
                {{ providerLabel(provider) }}
              </option>
            </select>
          </label>
          <label v-if="isCompatible" class="flex flex-col gap-1">
            <span class="inline-flex items-center gap-1">
              {{ $t('CREDENTIALS.FIELDS.BASE_URL') }}
              <HelpTip :text="$t('CREDENTIALS.HELP.BASE_URL')" />
            </span>
            <input
              v-model="form.base_url"
              type="url"
              class="!mb-0"
              :placeholder="$t('CREDENTIALS.PLACEHOLDERS.BASE_URL')"
              @change="loadModels"
            />
          </label>
          <label class="flex flex-col gap-1">
            <span class="inline-flex items-center gap-1">
              {{ $t('CREDENTIALS.FIELDS.API_KEY') }}
              <HelpTip :text="$t('CREDENTIALS.HELP.API_KEY')" />
            </span>
            <input
              v-model="form.api_key"
              type="password"
              autocomplete="new-password"
              class="!mb-0"
              :placeholder="
                editing
                  ? $t('CREDENTIALS.KEEP_KEY', { key: editing.masked_key })
                  : ''
              "
              @change="loadModels"
            />
          </label>
          <label v-if="usesModels" class="flex flex-col gap-1">
            <span class="inline-flex items-center gap-1">
              {{ $t('CREDENTIALS.FIELDS.DEFAULT_MODEL') }}
              <HelpTip :text="$t('CREDENTIALS.HELP.DEFAULT_MODEL')" />
            </span>
            <input
              v-model="form.default_model"
              type="text"
              list="credential-models"
              class="!mb-0"
              :placeholder="$t('CREDENTIALS.PLACEHOLDERS.DEFAULT_MODEL')"
            />
            <datalist id="credential-models">
              <option
                v-for="model in models"
                :key="model.id"
                :value="model.id"
                :label="kindLabel(model)"
              />
            </datalist>
            <span class="text-label-small text-n-slate-11">
              <template v-if="isLoadingModels">
                {{ $t('CREDENTIALS.MODELS_LOADING') }}
              </template>
              <template v-else-if="modelsError">
                {{ $t('CREDENTIALS.MODELS_FAILED', { error: modelsError }) }}
              </template>
              <template v-else-if="models.length">
                {{ $t('CREDENTIALS.MODELS_FOUND', { count: models.length }) }}
              </template>
              <template v-else>
                {{ $t('CREDENTIALS.MODELS_HINT') }}
              </template>
            </span>
          </label>
        </div>
      </Dialog>
    </template>
  </SettingsLayout>
</template>
