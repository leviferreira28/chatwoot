<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import Switch from 'dashboard/components-next/switch/Switch.vue';

// Closing a conversation offers to register it in HubSoft; here the administrator makes it
// required (the agent can't close without registering it) or keeps it as an offer
const { t } = useI18n();
const { currentAccount, updateAccount } = useAccount();

const required = ref(false);
const isSaving = ref(false);

const load = account => {
  required.value = account?.settings?.hubsoft_ticket_required === true;
};
load(currentAccount.value);
watch(currentAccount, load);

const save = async value => {
  const previous = required.value;
  required.value = value;
  isSaving.value = true;
  try {
    await updateAccount({ hubsoft_ticket_required: value }, { silent: true });
    useAlert(t('HUBSOFT_TICKET_ON_CLOSE.SAVED'));
  } catch (error) {
    required.value = previous;
    useAlert(t('HUBSOFT_TICKET_ON_CLOSE.ERROR'));
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <div
    class="flex flex-col gap-3 w-full px-5 py-4 outline-1 outline outline-n-container rounded-xl bg-n-solid-2"
  >
    <div>
      <h3 class="text-heading-2 text-n-slate-12">
        {{ t('HUBSOFT_TICKET_ON_CLOSE.TITLE') }}
      </h3>
      <p class="mb-0 text-body-para text-n-slate-11">
        {{ t('HUBSOFT_TICKET_ON_CLOSE.NOTE') }}
      </p>
    </div>
    <label
      class="flex items-center gap-2 text-body-main text-n-slate-12 cursor-pointer"
    >
      <Switch
        :model-value="required"
        :disabled="isSaving"
        @update:model-value="save"
      />
      {{ t('HUBSOFT_TICKET_ON_CLOSE.REQUIRED') }}
    </label>
  </div>
</template>
