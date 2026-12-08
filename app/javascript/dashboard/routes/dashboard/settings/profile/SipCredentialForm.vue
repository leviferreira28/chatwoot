<script setup>
import { onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import SipCredentialAPI from 'dashboard/api/sipCredential';
import { useSoftphone } from 'dashboard/composables/useSoftphone';
import Input from 'dashboard/components-next/input/Input.vue';
import Button from 'dashboard/components-next/button/Button.vue';

const { t } = useI18n();
const { settings, start, stop } = useSoftphone();

const sipUsername = ref('');
const sipPassword = ref('');
const isSaving = ref(false);

const isServerMissing = () =>
  settings.value &&
  (!settings.value.websocket_url || !settings.value.sip_domain);

const save = async () => {
  isSaving.value = true;
  try {
    await SipCredentialAPI.save({
      sipUsername: sipUsername.value.trim(),
      sipPassword: sipPassword.value,
    });
    sipPassword.value = '';
    await start();
    useAlert(t('SOFTPHONE.SETTINGS.SAVED'));
  } catch (error) {
    useAlert(error?.response?.data?.message || t('SOFTPHONE.SETTINGS.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

const remove = async () => {
  await SipCredentialAPI.remove();
  stop();
  sipUsername.value = '';
  settings.value = { ...settings.value, configured: false };
  useAlert(t('SOFTPHONE.SETTINGS.REMOVED'));
};

onMounted(async () => {
  const response = await SipCredentialAPI.show();
  settings.value = response.data;
  sipUsername.value = response.data.sip_username || '';
});
</script>

<template>
  <div class="flex flex-col gap-4">
    <p v-if="isServerMissing()" class="text-body-main text-n-ruby-11">
      {{ $t('SOFTPHONE.SETTINGS.SERVER_MISSING') }}
    </p>
    <Input v-model="sipUsername" :label="$t('SOFTPHONE.SETTINGS.USERNAME')" />
    <Input
      v-model="sipPassword"
      type="password"
      autocomplete="new-password"
      :label="$t('SOFTPHONE.SETTINGS.PASSWORD')"
      :message="
        settings?.configured ? $t('SOFTPHONE.SETTINGS.PASSWORD_KEEP') : ''
      "
    />
    <div class="flex gap-2">
      <Button
        :label="$t('SOFTPHONE.SETTINGS.SAVE')"
        :is-loading="isSaving"
        :disabled="
          !sipUsername.trim() || (!settings?.configured && !sipPassword)
        "
        @click="save"
      />
      <Button
        v-if="settings?.configured"
        :label="$t('SOFTPHONE.SETTINGS.REMOVE')"
        ruby
        faded
        @click="remove"
      />
    </div>
  </div>
</template>
