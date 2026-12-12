<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import Switch from 'dashboard/components-next/switch/Switch.vue';

// Filter of the mobile ninth digit: numbers typed to start a WhatsApp conversation are saved
// the way WhatsApp knows them (without the nine from area code 31 up). Calls keep it. Off
// by default.
const { t } = useI18n();
const { currentAccount, updateAccount } = useAccount();

const filterOn = account =>
  account?.settings?.whatsapp_strip_ninth_digit === true;

const enabled = ref(filterOn(currentAccount.value));
const isSaving = ref(false);

watch(currentAccount, account => {
  enabled.value = filterOn(account);
});

const save = async value => {
  enabled.value = value;
  isSaving.value = true;
  try {
    await updateAccount(
      { whatsapp_strip_ninth_digit: value },
      { silent: true }
    );
    useAlert(t('WHATSAPP_NINTH_DIGIT.SAVED'));
  } catch (error) {
    enabled.value = !value;
    useAlert(t('WHATSAPP_NINTH_DIGIT.ERROR'));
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
        {{ t('WHATSAPP_NINTH_DIGIT.TITLE') }}
      </h3>
      <p class="mb-0 text-body-para text-n-slate-11">
        {{ t('WHATSAPP_NINTH_DIGIT.NOTE') }}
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
