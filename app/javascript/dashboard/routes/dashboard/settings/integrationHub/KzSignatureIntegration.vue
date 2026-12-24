<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import KzSignatureSettingAPI from 'dashboard/api/kzSignatureSetting';
import CredentialsAPI from 'dashboard/api/credentials';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import IntegrationRemoval from 'dashboard/components-next/integration/IntegrationRemoval.vue';
import KzSignatureOptions from 'dashboard/components-next/zapsign/KzSignatureOptions.vue';
import KzSignatureTemplates from './KzSignatureTemplates.vue';

// Integração › KzSign: the company's A1 certificate (checked before it is kept;
// only who it belongs to and until when are shown), the timestamp server and the link's
// validity, then the contract models and the AI credential of the identity check. Turning it off stops new sends; removing it erases the
// certificate and settings, only once no contract is waiting or being sealed.
const { t, locale } = useI18n();

const isLoading = ref(true);
const isSaving = ref(false);
const setting = ref({});
const certificateFile = ref(null);
const certificateInput = ref(null);
const password = ref('');
const tsaUrl = ref('');
const linkDays = ref(7);
const credentials = ref([]);
const aiCredentialId = ref('');
const aiModel = ref('');
const refusedPhotosDays = ref(7);

// The services whose models read images (the identity check sends the document and the selfie)
const VISION_PROVIDERS = ['openai', 'gemini', 'anthropic', 'openai_compatible'];
const visionCredentials = computed(() =>
  credentials.value.filter(item => VISION_PROVIDERS.includes(item.provider))
);
const credentialLabel = credential =>
  credential.global
    ? t('KZ_SIGNATURE.AI.GLOBAL_OPTION', { name: credential.name })
    : credential.name;
const aiModelPlaceholder = computed(() => {
  const model = visionCredentials.value.find(
    item => item.id === Number(aiCredentialId.value)
  )?.default_model;
  return model ? t('KZ_SIGNATURE.AI.MODEL_DEFAULT', { model }) : '';
});

const expiresAt = computed(() =>
  setting.value.certificate_expires_at
    ? new Date(setting.value.certificate_expires_at).toLocaleDateString(
        // The app's locales use "_" (pt_BR); the browser takes BCP 47 (pt-BR)
        locale.value.replace('_', '-')
      )
    : ''
);

const isExpired = computed(
  () =>
    !!setting.value.certificate_expires_at &&
    new Date(setting.value.certificate_expires_at) < new Date()
);

const apply = data => {
  setting.value = data;
  tsaUrl.value = data.tsa_url || '';
  linkDays.value = data.link_days;
  aiCredentialId.value = data.ai_credential_id || '';
  aiModel.value = data.ai_model || '';
  refusedPhotosDays.value = data.refused_photos_days;
};

const errorOf = error =>
  error?.response?.data?.error || t('KZ_SIGNATURE.SAVE_ERROR');

const save = async values => {
  isSaving.value = true;
  try {
    const { data } = await KzSignatureSettingAPI.save(values);
    apply(data);
    useAlert(t('KZ_SIGNATURE.SAVED'));
    return true;
  } catch (error) {
    useAlert(errorOf(error));
    return false;
  } finally {
    isSaving.value = false;
  }
};

const saveCertificate = async () => {
  const saved = await save({
    certificate: certificateFile.value,
    password: password.value,
  });
  if (!saved) return;
  certificateFile.value = null;
  password.value = '';
  certificateInput.value.value = '';
};

const saveOptions = () =>
  save({ tsaUrl: tsaUrl.value.trim(), linkDays: linkDays.value });

const toggle = enabled => save({ enabled });

const saveAi = () =>
  save({
    aiCredentialId: aiCredentialId.value,
    aiModel: aiCredentialId.value ? aiModel.value.trim() : '',
    refusedPhotosDays: refusedPhotosDays.value,
  });

const loadCredentials = async () => {
  try {
    const { data } = await CredentialsAPI.get();
    credentials.value = data.payload;
  } catch (error) {
    credentials.value = [];
  }
};

const removalBlocked = computed(() =>
  setting.value.contracts_in_progress
    ? t('KZ_SIGNATURE.REMOVE_BLOCKED', {
        count: setting.value.contracts_in_progress,
      })
    : ''
);

const load = async () => {
  const { data } = await KzSignatureSettingAPI.show();
  apply(data);
};

const removeSetting = () => KzSignatureSettingAPI.remove();

onMounted(async () => {
  try {
    await Promise.all([load(), loadCredentials()]);
  } finally {
    isLoading.value = false;
  }
});
</script>

<template>
  <SettingsLayout :is-loading="isLoading">
    <template #header>
      <BaseSettingsHeader
        :title="$t('KZ_SIGNATURE.TITLE')"
        :description="$t('KZ_SIGNATURE.PAGE_DESCRIPTION')"
        :back-button-label="$t('INTEGRATION_HUB.BACK')"
        feature-name="integrations"
      >
        <template #actions>
          <HelpTip
            :title="$t('KZ_SIGNATURE.TITLE')"
            :text="$t('KZ_SIGNATURE.HELP')"
          />
        </template>
      </BaseSettingsHeader>
    </template>
    <template #body>
      <div class="flex flex-col gap-6 max-w-2xl">
        <label
          v-if="setting.configured"
          class="flex items-center gap-3 text-body-main text-n-slate-12"
        >
          <Switch
            :model-value="setting.enabled"
            :disabled="isSaving"
            @update:model-value="toggle"
          />
          {{ $t('KZ_SIGNATURE.ENABLED') }}
        </label>
        <section class="flex flex-col gap-3">
          <span class="text-heading-3 text-n-slate-12">
            {{ $t('KZ_SIGNATURE.CERTIFICATE') }}
          </span>
          <div
            v-if="setting.configured"
            class="flex flex-col gap-1 p-3 rounded-lg bg-n-alpha-1 text-label-small"
          >
            <span class="text-n-slate-12">{{
              setting.certificate_subject
            }}</span>
            <span class="text-n-slate-11">
              {{
                $t('KZ_SIGNATURE.CERTIFICATE_INFO', {
                  issuer: setting.certificate_issuer,
                  date: expiresAt,
                })
              }}
            </span>
            <span v-if="isExpired" class="text-n-ruby-11">
              {{ $t('KZ_SIGNATURE.CERTIFICATE_EXPIRED') }}
            </span>
            <span v-else-if="setting.expiring_soon" class="text-n-amber-11">
              {{ $t('KZ_SIGNATURE.CERTIFICATE_EXPIRING') }}
            </span>
          </div>
          <p v-else class="text-label-small text-n-slate-11">
            {{ $t('KZ_SIGNATURE.CERTIFICATE_MISSING') }}
          </p>
          <input
            ref="certificateInput"
            type="file"
            accept=".pfx,.p12"
            class="!mb-0 text-label-small"
            @change="certificateFile = $event.target.files[0] || null"
          />
          <input
            v-model="password"
            type="password"
            autocomplete="off"
            class="!mb-0"
            :placeholder="$t('KZ_SIGNATURE.CERTIFICATE_PASSWORD')"
          />
          <div>
            <Button
              :label="
                setting.configured
                  ? $t('KZ_SIGNATURE.REPLACE_CERTIFICATE')
                  : $t('KZ_SIGNATURE.SAVE_CERTIFICATE')
              "
              icon="i-lucide-shield-check"
              sm
              :is-loading="isSaving"
              :disabled="!certificateFile || !password"
              @click="saveCertificate"
            />
          </div>
        </section>

        <section class="flex flex-col gap-3 pt-6 border-t border-n-weak">
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('KZ_SIGNATURE.TSA_URL') }}
            <input
              v-model="tsaUrl"
              type="url"
              class="!mb-0 font-mono"
              :placeholder="setting.default_tsa_url"
            />
            <span>{{ $t('KZ_SIGNATURE.TSA_HINT') }}</span>
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('KZ_SIGNATURE.LINK_DAYS') }}
            <input
              v-model.number="linkDays"
              type="number"
              min="1"
              max="30"
              class="!mb-0"
            />
          </label>
          <div>
            <Button
              :label="$t('KZ_SIGNATURE.SAVE')"
              sm
              :is-loading="isSaving"
              @click="saveOptions"
            />
          </div>
        </section>

        <section class="flex flex-col gap-3 pt-6 border-t border-n-weak">
          <span class="text-heading-3 text-n-slate-12">
            {{ $t('KZ_SIGNATURE.TEMPLATES.TITLE') }}
          </span>
          <KzSignatureTemplates />
        </section>

        <section
          v-if="setting.configured && setting.pdf_options"
          class="flex flex-col gap-3"
        >
          <span class="text-heading-3 text-n-slate-12">
            {{ $t('KZ_SIGNATURE.PDF_OPTIONS.TITLE') }}
          </span>
          <p class="mb-0 text-body-main text-n-slate-11">
            {{ $t('KZ_SIGNATURE.PDF_OPTIONS.HINT') }}
          </p>
          <div class="p-3 rounded-lg bg-n-alpha-2">
            <KzSignatureOptions
              :model-value="setting.pdf_options"
              :disabled="isSaving"
              @update:model-value="save({ pdfOptions: $event })"
            />
          </div>
        </section>

        <section
          v-if="setting.configured"
          class="flex flex-col gap-3 pt-6 border-t border-n-weak"
        >
          <span class="flex items-center gap-1 text-heading-3 text-n-slate-12">
            {{ $t('KZ_SIGNATURE.AI.TITLE') }}
            <HelpTip
              :title="$t('KZ_SIGNATURE.AI.TITLE')"
              :text="$t('KZ_SIGNATURE.AI.HELP')"
            />
          </span>
          <p class="mb-0 text-body-main text-n-slate-11">
            {{ $t('KZ_SIGNATURE.AI.HINT') }}
          </p>
          <p
            v-if="!visionCredentials.length"
            class="mb-0 text-label-small text-n-amber-11"
          >
            {{ $t('KZ_SIGNATURE.AI.NONE') }}
          </p>
          <div
            v-else
            class="grid grid-cols-1 md:grid-cols-[1fr_1fr_auto_auto] items-end gap-3"
          >
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('KZ_SIGNATURE.AI.CREDENTIAL') }}
              <select v-model="aiCredentialId" class="!mb-0">
                <option value="">{{ $t('KZ_SIGNATURE.AI.OFF') }}</option>
                <option
                  v-for="credential in visionCredentials"
                  :key="credential.id"
                  :value="credential.id"
                >
                  {{ credentialLabel(credential) }}
                </option>
              </select>
            </label>
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('KZ_SIGNATURE.AI.MODEL') }}
              <input
                v-model="aiModel"
                type="text"
                class="!mb-0"
                :disabled="!aiCredentialId"
                :placeholder="aiModelPlaceholder"
              />
            </label>
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              <span class="flex items-center gap-1">
                {{ $t('KZ_SIGNATURE.AI.REFUSED_DAYS') }}
                <HelpTip
                  :title="$t('KZ_SIGNATURE.AI.REFUSED_DAYS')"
                  :text="$t('KZ_SIGNATURE.AI.REFUSED_DAYS_HELP')"
                />
              </span>
              <input
                v-model.number="refusedPhotosDays"
                type="number"
                min="1"
                max="30"
                class="!mb-0 md:w-32"
              />
            </label>
            <Button
              :label="$t('KZ_SIGNATURE.AI.SAVE')"
              sm
              :is-loading="isSaving"
              @click="saveAi"
            />
          </div>
        </section>

        <IntegrationRemoval
          v-if="setting.configured"
          :impact="$t('INTEGRATION_REMOVAL.IMPACT.KZ_SIGNATURE')"
          :blocked-reason="removalBlocked"
          :remove="removeSetting"
          @removed="load"
        />
      </div>
    </template>
  </SettingsLayout>
</template>
