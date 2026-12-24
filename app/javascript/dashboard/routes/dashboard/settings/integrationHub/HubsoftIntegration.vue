<script setup>
import { onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import HubsoftSettingAPI from 'dashboard/api/hubsoftSetting';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import IntegrationRemoval from 'dashboard/components-next/integration/IntegrationRemoval.vue';

const { t } = useI18n();

const isLoading = ref(true);
const isSaving = ref(false);
const isTesting = ref(false);
const isConfigured = ref(false);
const secretsSaved = ref(false);
const form = ref({
  enabled: true,
  base_url: '',
  client_id: '',
  client_secret: '',
  username: '',
  password: '',
  pix_key: '',
  pix_key_type: '',
  max_promise_days: 3,
  show_pppoe_password: true,
});

// Types of PIX key the official WhatsApp API accepts
const PIX_KEY_TYPES = ['CNPJ', 'CPF', 'EMAIL', 'PHONE', 'EVP'];

const fillForm = data => {
  isConfigured.value = data.configured;
  secretsSaved.value = data.secrets_saved;
  form.value = {
    enabled: data.configured ? data.enabled : true,
    base_url: data.base_url || '',
    client_id: data.client_id || '',
    client_secret: '',
    username: data.username || '',
    password: '',
    pix_key: data.pix_key || '',
    pix_key_type: data.pix_key_type || '',
    max_promise_days: data.max_promise_days || 3,
    show_pppoe_password: data.show_pppoe_password !== false,
  };
};

// A refused test or save comes in error; a rejected field in message
const errorMessage = (error, fallback) =>
  error?.response?.data?.error || error?.response?.data?.message || fallback;

const save = async () => {
  isSaving.value = true;
  try {
    const response = await HubsoftSettingAPI.save(form.value);
    fillForm(response.data);
    useAlert(t('INTEGRATION_HUB.HUBSOFT.SAVED'));
  } catch (error) {
    useAlert(errorMessage(error, t('INTEGRATION_HUB.HUBSOFT.SAVE_ERROR')));
  } finally {
    isSaving.value = false;
  }
};

const testConnection = async () => {
  isTesting.value = true;
  try {
    const response = await HubsoftSettingAPI.test();
    useAlert(response.data.message);
  } catch (error) {
    useAlert(errorMessage(error, t('INTEGRATION_HUB.HUBSOFT.TEST_ERROR')));
  } finally {
    isTesting.value = false;
  }
};

const load = async () => {
  const response = await HubsoftSettingAPI.show();
  fillForm(response.data);
};

const removeSetting = () => HubsoftSettingAPI.remove();

onMounted(async () => {
  try {
    await load();
  } finally {
    isLoading.value = false;
  }
});
</script>

<template>
  <SettingsLayout :is-loading="isLoading">
    <template #header>
      <BaseSettingsHeader
        :title="$t('INTEGRATION_HUB.HUBSOFT.TITLE')"
        :description="$t('INTEGRATION_HUB.HUBSOFT.PAGE_DESCRIPTION')"
        :back-button-label="$t('INTEGRATION_HUB.BACK')"
        feature-name="integrations"
      />
    </template>
    <template #body>
      <div class="flex flex-col gap-6 max-w-2xl">
        <label class="flex items-center gap-3 text-body-main text-n-slate-12">
          <Switch v-model="form.enabled" />
          {{ $t('INTEGRATION_HUB.HUBSOFT.ENABLED') }}
        </label>

        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('INTEGRATION_HUB.HUBSOFT.BASE_URL') }}
          <input
            v-model.trim="form.base_url"
            type="url"
            class="!mb-0 font-mono"
            :placeholder="$t('INTEGRATION_HUB.HUBSOFT.BASE_URL_PLACEHOLDER')"
          />
        </label>

        <div class="grid gap-4 sm:grid-cols-2">
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.HUBSOFT.CLIENT_ID') }}
            <input
              v-model.trim="form.client_id"
              type="text"
              autocomplete="off"
              class="!mb-0 font-mono"
            />
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.HUBSOFT.CLIENT_SECRET') }}
            <input
              v-model="form.client_secret"
              type="password"
              autocomplete="new-password"
              class="!mb-0 font-mono"
              :placeholder="
                secretsSaved ? $t('INTEGRATION_HUB.HUBSOFT.SECRET_KEEP') : ''
              "
            />
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.HUBSOFT.USERNAME') }}
            <input
              v-model.trim="form.username"
              type="text"
              autocomplete="off"
              class="!mb-0"
            />
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.HUBSOFT.PASSWORD') }}
            <input
              v-model="form.password"
              type="password"
              autocomplete="new-password"
              class="!mb-0"
              :placeholder="
                secretsSaved ? $t('INTEGRATION_HUB.HUBSOFT.SECRET_KEEP') : ''
              "
            />
          </label>
        </div>

        <div class="flex flex-col gap-2">
          <span class="text-label text-n-slate-12">
            {{ $t('INTEGRATION_HUB.HUBSOFT.RULES.TITLE') }}
          </span>
          <p class="mb-0 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.HUBSOFT.RULES.NOTE') }}
          </p>
          <label
            class="flex flex-col gap-1 max-w-[16rem] text-label-small text-n-slate-11"
          >
            {{ $t('INTEGRATION_HUB.HUBSOFT.RULES.MAX_PROMISE_DAYS') }}
            <input
              v-model.number="form.max_promise_days"
              type="number"
              min="1"
              max="30"
              class="!mb-0"
            />
            <span>{{
              $t('INTEGRATION_HUB.HUBSOFT.RULES.MAX_PROMISE_DAYS_HELP')
            }}</span>
          </label>
          <label
            class="flex items-center gap-2 text-label-small text-n-slate-12"
          >
            <input
              v-model="form.show_pppoe_password"
              type="checkbox"
              class="!m-0"
            />
            {{ $t('INTEGRATION_HUB.HUBSOFT.RULES.SHOW_PPPOE_PASSWORD') }}
          </label>
        </div>

        <div class="flex flex-col gap-2">
          <span class="text-label text-n-slate-12">
            {{ $t('INTEGRATION_HUB.HUBSOFT.PIX_TITLE') }}
          </span>
          <p class="mb-0 text-label-small text-n-slate-11">
            {{ $t('INTEGRATION_HUB.HUBSOFT.PIX_NOTE') }}
          </p>
          <div class="grid gap-4 sm:grid-cols-[10rem_1fr]">
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('INTEGRATION_HUB.HUBSOFT.PIX_KEY_TYPE') }}
              <select v-model="form.pix_key_type" class="!mb-0">
                <option value="">
                  {{ $t('INTEGRATION_HUB.HUBSOFT.PIX_KEY_NONE') }}
                </option>
                <option v-for="type in PIX_KEY_TYPES" :key="type" :value="type">
                  {{ type }}
                </option>
              </select>
            </label>
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('INTEGRATION_HUB.HUBSOFT.PIX_KEY') }}
              <input
                v-model.trim="form.pix_key"
                type="text"
                autocomplete="off"
                class="!mb-0"
              />
            </label>
          </div>
        </div>

        <div class="flex flex-wrap gap-3">
          <Button
            :label="$t('INTEGRATION_HUB.HUBSOFT.SAVE')"
            :is-loading="isSaving"
            @click="save"
          />
          <Button
            v-if="isConfigured"
            :label="$t('INTEGRATION_HUB.HUBSOFT.TEST')"
            :is-loading="isTesting"
            icon="i-lucide-plug"
            slate
            faded
            @click="testConnection"
          />
        </div>
        <p class="text-body-main text-n-slate-11">
          {{ $t('INTEGRATION_HUB.HUBSOFT.USAGE_HINT') }}
        </p>
        <IntegrationRemoval
          v-if="isConfigured"
          :impact="$t('INTEGRATION_REMOVAL.IMPACT.HUBSOFT')"
          :remove="removeSetting"
          @removed="load"
        />
      </div>
    </template>
  </SettingsLayout>
</template>
