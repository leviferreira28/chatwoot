<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useIntervalFn } from '@vueuse/core';
import format from 'date-fns/format';
import fromUnixTime from 'date-fns/fromUnixTime';
import { useAlert } from 'dashboard/composables';
import MediaBackupSettingAPI from 'dashboard/api/mediaBackupSetting';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';

const STATUS_REFRESH_MS = 15000;
const DATE_TIME_FORMAT = 'dd/MM/yyyy HH:mm';

const { t } = useI18n();

const isLoading = ref(true);
const isSaving = ref(false);
const isTesting = ref(false);
const isRunning = ref(false);
const status = ref({});
const form = ref({
  enabled: true,
  endpoint: '',
  region: '',
  bucket: '',
  prefix: '',
  force_path_style: false,
  access_key_id: '',
  secret_access_key: '',
});

const lastRunLabel = computed(() =>
  status.value.last_run_at
    ? format(fromUnixTime(status.value.last_run_at), DATE_TIME_FORMAT)
    : t('INTEGRATION_HUB.BACKUP.NEVER')
);

const fillStatus = data => {
  status.value = data;
};

const fillForm = data => {
  fillStatus(data);
  form.value = {
    enabled: data.configured ? data.enabled : true,
    endpoint: data.endpoint || '',
    region: data.region || '',
    bucket: data.bucket || '',
    prefix: data.prefix || '',
    force_path_style: data.force_path_style,
    access_key_id: data.access_key_id || '',
    secret_access_key: '',
  };
};

const errorMessage = (error, fallback) =>
  error?.response?.data?.message || fallback;

const save = async () => {
  isSaving.value = true;
  try {
    const response = await MediaBackupSettingAPI.save(form.value);
    fillForm(response.data);
    useAlert(t('INTEGRATION_HUB.BACKUP.SAVED'));
  } catch (error) {
    useAlert(errorMessage(error, t('INTEGRATION_HUB.BACKUP.SAVE_ERROR')));
  } finally {
    isSaving.value = false;
  }
};

const runAction = async (action, loadingRef) => {
  loadingRef.value = true;
  try {
    const response = await action();
    useAlert(response.data.message);
  } catch (error) {
    useAlert(errorMessage(error, t('INTEGRATION_HUB.BACKUP.ACTION_ERROR')));
  } finally {
    loadingRef.value = false;
  }
};

const testConnection = () => runAction(MediaBackupSettingAPI.test, isTesting);
const runNow = () => runAction(MediaBackupSettingAPI.run, isRunning);

const refreshStatus = async () => {
  if (!status.value.configured) return;
  const response = await MediaBackupSettingAPI.show();
  fillStatus(response.data);
};

useIntervalFn(() => {
  refreshStatus().catch(() => {});
}, STATUS_REFRESH_MS);

onMounted(async () => {
  try {
    const response = await MediaBackupSettingAPI.show();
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
        :title="$t('INTEGRATION_HUB.BACKUP.TITLE')"
        :description="$t('INTEGRATION_HUB.BACKUP.PAGE_DESCRIPTION')"
        :back-button-label="$t('INTEGRATION_HUB.BACK')"
        feature-name="integrations"
      />
    </template>
    <template #body>
      <div class="flex flex-col gap-6 max-w-2xl">
        <section
          v-if="status.configured"
          class="grid gap-3 p-4 rounded-xl outline outline-1 -outline-offset-1 outline-n-weak sm:grid-cols-3"
        >
          <div class="flex flex-col">
            <span class="text-label-small text-n-slate-11">
              {{ $t('INTEGRATION_HUB.BACKUP.LAST_RUN') }}
            </span>
            <span class="text-body-main text-n-slate-12">
              {{ lastRunLabel }}
            </span>
          </div>
          <div class="flex flex-col">
            <span class="text-label-small text-n-slate-11">
              {{ $t('INTEGRATION_HUB.BACKUP.COPIED') }}
            </span>
            <span class="text-body-main text-n-slate-12 tabular-nums">
              {{ status.backed_up_count }}
            </span>
          </div>
          <div class="flex flex-col">
            <span class="text-label-small text-n-slate-11">
              {{ $t('INTEGRATION_HUB.BACKUP.PENDING') }}
            </span>
            <span class="text-body-main text-n-slate-12 tabular-nums">
              {{ status.pending_count }}
            </span>
          </div>
          <p
            v-if="status.last_error"
            class="sm:col-span-3 text-label-small text-n-ruby-11"
          >
            {{ $t('INTEGRATION_HUB.BACKUP.LAST_ERROR') }}
            {{ status.last_error }}
          </p>
        </section>

        <label class="flex items-center gap-3 text-body-main text-n-slate-12">
          <Switch v-model="form.enabled" />
          {{ $t('INTEGRATION_HUB.BACKUP.ENABLED') }}
        </label>

        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('INTEGRATION_HUB.BACKUP.ENDPOINT') }}
          <input
            v-model.trim="form.endpoint"
            type="url"
            class="!mb-0 font-mono"
            :placeholder="$t('INTEGRATION_HUB.BACKUP.ENDPOINT_PLACEHOLDER')"
          />
          <span>{{ $t('INTEGRATION_HUB.BACKUP.ENDPOINT_HINT') }}</span>
        </label>

        <div class="grid gap-4 sm:grid-cols-2">
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.BACKUP.REGION') }}
            <input
              v-model.trim="form.region"
              type="text"
              class="!mb-0 font-mono"
              :placeholder="$t('INTEGRATION_HUB.BACKUP.REGION_PLACEHOLDER')"
            />
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.BACKUP.BUCKET') }}
            <input
              v-model.trim="form.bucket"
              type="text"
              class="!mb-0 font-mono"
            />
          </label>
        </div>

        <div class="grid gap-4 sm:grid-cols-2">
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.BACKUP.ACCESS_KEY_ID') }}
            <input
              v-model.trim="form.access_key_id"
              type="text"
              autocomplete="off"
              class="!mb-0 font-mono"
            />
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.BACKUP.SECRET') }}
            <input
              v-model="form.secret_access_key"
              type="password"
              autocomplete="new-password"
              class="!mb-0 font-mono"
              :placeholder="
                status.secret_saved ? $t('INTEGRATION_HUB.BACKUP.SECRET_KEEP') : ''
              "
            />
          </label>
        </div>

        <label
          class="flex flex-col gap-1 max-w-sm text-label-small text-n-slate-11"
        >
          {{ $t('INTEGRATION_HUB.BACKUP.PREFIX') }}
          <input
            v-model.trim="form.prefix"
            type="text"
            class="!mb-0 font-mono"
            :placeholder="$t('INTEGRATION_HUB.BACKUP.PREFIX_PLACEHOLDER')"
          />
        </label>

        <label class="flex items-center gap-3 text-body-main text-n-slate-12">
          <Switch v-model="form.force_path_style" />
          {{ $t('INTEGRATION_HUB.BACKUP.PATH_STYLE') }}
        </label>

        <div class="flex flex-wrap gap-3">
          <Button
            :label="$t('INTEGRATION_HUB.BACKUP.SAVE')"
            :is-loading="isSaving"
            @click="save"
          />
          <template v-if="status.configured">
            <Button
              :label="$t('INTEGRATION_HUB.BACKUP.TEST')"
              :is-loading="isTesting"
              icon="i-lucide-plug"
              slate
              faded
              @click="testConnection"
            />
            <Button
              :label="$t('INTEGRATION_HUB.BACKUP.RUN_NOW')"
              :is-loading="isRunning"
              icon="i-lucide-upload-cloud"
              slate
              faded
              @click="runNow"
            />
          </template>
        </div>
        <p class="text-body-main text-n-slate-11">
          {{ $t('INTEGRATION_HUB.BACKUP.USAGE_HINT') }}
        </p>
      </div>
    </template>
  </SettingsLayout>
</template>
