<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useCustomerCall } from 'dashboard/composables/useCustomerCall';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// "Como deseja ligar?": the phone line or the customer's WhatsApp through a channel route
const { t } = useI18n();
const { pendingOptions, pendingPhone, choose, dismiss } = useCustomerCall();
const dialogRef = ref(null);

const labelFor = option =>
  option.channelName
    ? t('SOFTPHONE.CALL_ROUTES.WHATSAPP_CHANNEL', { name: option.channelName })
    : t('SOFTPHONE.CALL_ROUTES.PHONE');

const options = computed(() =>
  pendingOptions.value.map(option => ({ ...option, label: labelFor(option) }))
);

watch(pendingOptions, list => {
  if (list.length) dialogRef.value?.open();
  else dialogRef.value?.close();
});

const pick = option => {
  choose(option);
};
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('SOFTPHONE.CALL_CHOICE.TITLE')"
    :description="
      $t('SOFTPHONE.CALL_CHOICE.DESCRIPTION', { phone: pendingPhone })
    "
    :show-confirm-button="false"
    width="sm"
    @close="dismiss"
  >
    <div class="flex flex-col gap-2">
      <button
        v-for="option in options"
        :key="option.key"
        type="button"
        class="flex items-center gap-3 px-3 py-2.5 rounded-xl text-start outline outline-1 outline-n-weak hover:bg-n-alpha-1 hover:outline-n-brand"
        @click="pick(option)"
      >
        <span
          class="grid place-content-center size-9 rounded-lg"
          :class="
            option.channelName
              ? 'bg-n-teal-9/10 text-n-teal-11'
              : 'bg-n-blue-9/10 text-n-blue-11'
          "
        >
          <span class="size-5" :class="option.icon" />
        </span>
        <span class="flex flex-col min-w-0">
          <span class="text-body-main font-medium text-n-slate-12 truncate">
            {{ option.label }}
          </span>
          <span class="text-label-small text-n-slate-11 tabular-nums">
            {{ option.number }}
          </span>
        </span>
      </button>
    </div>
  </Dialog>
</template>
