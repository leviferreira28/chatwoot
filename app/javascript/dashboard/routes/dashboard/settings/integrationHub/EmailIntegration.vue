<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import SmtpSettingAPI from 'dashboard/api/smtpSetting';
import {
  SMTP_PRESETS,
  SMTP_SECURITY_OPTIONS,
} from 'dashboard/helper/smtpPresets';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import Select from 'dashboard/components-next/select/Select.vue';

const { t } = useI18n();

const isLoading = ref(true);
const isSaving = ref(false);
const isTesting = ref(false);
const isConfigured = ref(false);
const passwordSaved = ref(false);
const form = ref({
  enabled: true,
  address: '',
  port: 587,
  security: 'starttls',
  username: '',
  password: '',
  domain: '',
  sender_name: '',
  sender_email: '',
});

const presetLabels = computed(() => ({
  GMAIL: t('INTEGRATION_HUB.EMAIL.PRESETS.GMAIL'),
  MICROSOFT: t('INTEGRATION_HUB.EMAIL.PRESETS.MICROSOFT'),
  HOSTINGER: t('INTEGRATION_HUB.EMAIL.PRESETS.HOSTINGER'),
  ZOHO: t('INTEGRATION_HUB.EMAIL.PRESETS.ZOHO'),
}));

const securityLabels = computed(() => ({
  starttls: t('INTEGRATION_HUB.EMAIL.SECURITY_STARTTLS'),
  ssl: t('INTEGRATION_HUB.EMAIL.SECURITY_SSL'),
  none: t('INTEGRATION_HUB.EMAIL.SECURITY_NONE'),
}));

const securityOptions = computed(() =>
  SMTP_SECURITY_OPTIONS.map(value => ({
    value,
    label: securityLabels.value[value],
  }))
);

const fillForm = data => {
  isConfigured.value = data.configured;
  passwordSaved.value = data.password_saved;
  form.value = {
    enabled: data.configured ? data.enabled : true,
    address: data.address || '',
    port: data.port || 587,
    security: data.security || 'starttls',
    username: data.username || '',
    password: '',
    domain: data.domain || '',
    sender_name: data.sender_name || '',
    sender_email: data.sender_email || '',
  };
};

const usePreset = preset => {
  form.value.address = preset.address;
  form.value.port = preset.port;
  form.value.security = preset.security;
};

const errorMessage = (error, fallback) =>
  error?.response?.data?.message || fallback;

const save = async () => {
  isSaving.value = true;
  try {
    const response = await SmtpSettingAPI.save({
      ...form.value,
      port: Number(form.value.port),
    });
    fillForm(response.data);
    useAlert(t('INTEGRATION_HUB.EMAIL.SAVED'));
  } catch (error) {
    useAlert(errorMessage(error, t('INTEGRATION_HUB.EMAIL.SAVE_ERROR')));
  } finally {
    isSaving.value = false;
  }
};

const sendTest = async () => {
  isTesting.value = true;
  try {
    const response = await SmtpSettingAPI.sendTest();
    useAlert(response.data.message);
  } catch (error) {
    useAlert(errorMessage(error, t('INTEGRATION_HUB.EMAIL.TEST_ERROR')));
  } finally {
    isTesting.value = false;
  }
};

onMounted(async () => {
  try {
    const response = await SmtpSettingAPI.show();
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
        :title="$t('INTEGRATION_HUB.EMAIL.TITLE')"
        :description="$t('INTEGRATION_HUB.EMAIL.PAGE_DESCRIPTION')"
        :back-button-label="$t('INTEGRATION_HUB.BACK')"
        feature-name="integrations"
      />
    </template>
    <template #body>
      <div class="flex flex-col gap-6 max-w-2xl">
        <label class="flex items-center gap-3 text-body-main text-n-slate-12">
          <Switch v-model="form.enabled" />
          {{ $t('INTEGRATION_HUB.EMAIL.ENABLED') }}
        </label>

        <div class="flex flex-col gap-2">
          <span class="text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.EMAIL.PRESET') }}
          </span>
          <div class="flex flex-wrap gap-2">
            <Button
              v-for="preset in SMTP_PRESETS"
              :key="preset.key"
              :label="presetLabels[preset.key]"
              :faded="form.address !== preset.address"
              :slate="form.address !== preset.address"
              sm
              @click="usePreset(preset)"
            />
          </div>
        </div>

        <div class="grid gap-4 sm:grid-cols-[1fr_7rem]">
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.EMAIL.ADDRESS') }}
            <input
              v-model.trim="form.address"
              type="text"
              class="!mb-0 font-mono"
              :placeholder="$t('INTEGRATION_HUB.EMAIL.ADDRESS_PLACEHOLDER')"
            />
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.EMAIL.PORT') }}
            <input
              v-model.number="form.port"
              type="number"
              min="1"
              max="65535"
              class="!mb-0"
            />
          </label>
        </div>

        <label
          class="flex flex-col gap-1 max-w-xs text-label-small text-n-slate-11"
        >
          {{ $t('INTEGRATION_HUB.EMAIL.SECURITY') }}
          <Select v-model="form.security" :options="securityOptions" />
        </label>

        <div class="grid gap-4 sm:grid-cols-2">
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.EMAIL.USERNAME') }}
            <input
              v-model.trim="form.username"
              type="text"
              autocomplete="off"
              class="!mb-0"
            />
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.EMAIL.PASSWORD') }}
            <input
              v-model="form.password"
              type="password"
              autocomplete="new-password"
              class="!mb-0"
              :placeholder="
                passwordSaved ? $t('INTEGRATION_HUB.EMAIL.PASSWORD_KEEP') : ''
              "
            />
          </label>
        </div>
        <p class="text-label-small text-n-slate-11">
          {{ $t('INTEGRATION_HUB.EMAIL.PASSWORD_HINT') }}
        </p>

        <div class="grid gap-4 sm:grid-cols-2">
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.EMAIL.SENDER_NAME') }}
            <input
              v-model="form.sender_name"
              type="text"
              maxlength="100"
              class="!mb-0"
              :placeholder="$t('INTEGRATION_HUB.EMAIL.SENDER_NAME_PLACEHOLDER')"
            />
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.EMAIL.SENDER_EMAIL') }}
            <input
              v-model.trim="form.sender_email"
              type="email"
              class="!mb-0"
            />
          </label>
        </div>

        <label
          class="flex flex-col gap-1 max-w-sm text-label-small text-n-slate-11"
        >
          {{ $t('INTEGRATION_HUB.EMAIL.DOMAIN') }}
          <input v-model.trim="form.domain" type="text" class="!mb-0" />
          <span>{{ $t('INTEGRATION_HUB.EMAIL.DOMAIN_HINT') }}</span>
        </label>

        <div class="flex flex-wrap gap-3">
          <Button
            :label="$t('INTEGRATION_HUB.EMAIL.SAVE')"
            :is-loading="isSaving"
            @click="save"
          />
          <Button
            v-if="isConfigured"
            :label="$t('INTEGRATION_HUB.EMAIL.TEST')"
            :is-loading="isTesting"
            icon="i-lucide-send"
            slate
            faded
            @click="sendTest"
          />
        </div>
        <p class="text-body-main text-n-slate-11">
          {{ $t('INTEGRATION_HUB.EMAIL.USAGE_HINT') }}
        </p>
      </div>
    </template>
  </SettingsLayout>
</template>
