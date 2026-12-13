<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import Switch from 'dashboard/components-next/switch/Switch.vue';

// "Mensagem do dia" on the home page for everyone in the account. On by default.
const { t } = useI18n();
const { currentAccount, updateAccount } = useAccount();

const isOn = account => account?.settings?.daily_message_enabled !== false;

const enabled = ref(isOn(currentAccount.value));
const isSaving = ref(false);

watch(currentAccount, account => {
  enabled.value = isOn(account);
});

const save = async value => {
  enabled.value = value;
  isSaving.value = true;
  try {
    await updateAccount({ daily_message_enabled: value }, { silent: true });
    useAlert(t('DAILY_MESSAGE.SAVED'));
  } catch (error) {
    enabled.value = !value;
    useAlert(t('DAILY_MESSAGE.ERROR'));
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <div
    class="flex items-start justify-between gap-4 w-full px-5 py-4 outline-1 outline outline-n-container rounded-xl bg-n-solid-2"
  >
    <div>
      <h3 class="text-heading-2 text-n-slate-12">
        {{ t('DAILY_MESSAGE.SETTING_TITLE') }}
      </h3>
      <p class="mb-0 text-body-para text-n-slate-11">
        {{ t('DAILY_MESSAGE.SETTING_NOTE') }}
      </p>
    </div>
    <Switch
      :model-value="enabled"
      :disabled="isSaving"
      class="flex-shrink-0 mt-1"
      @update:model-value="save"
    />
  </div>
</template>
