<script setup>
import { computed } from 'vue';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';

// Alerts set on the customer's or the service's record in HubSoft, with a button that puts
// the text in the reply box for the agent to review and send
const props = defineProps({
  customerAlert: { type: String, default: '' },
  serviceAlert: { type: String, default: '' },
});

const alerts = computed(() =>
  [
    { key: 'customer', text: props.customerAlert },
    { key: 'service', text: props.serviceAlert },
  ].filter(alert => alert.text)
);

const sendToCustomer = text => {
  emitter.emit(BUS_EVENTS.INSERT_INTO_RICH_EDITOR, text);
};
</script>

<template>
  <div v-if="alerts.length" class="flex flex-col gap-2">
    <div
      v-for="alert in alerts"
      :key="alert.key"
      class="flex flex-col gap-1.5 px-2.5 py-2 rounded-lg bg-n-amber-9/10 text-n-amber-11"
    >
      <span class="flex items-center gap-1.5 text-label-small">
        <span class="i-lucide-triangle-alert size-3.5" />
        {{
          alert.key === 'customer'
            ? $t('HUBSOFT.ALERTS.CUSTOMER')
            : $t('HUBSOFT.ALERTS.SERVICE')
        }}
      </span>
      <span class="text-body-main whitespace-pre-line break-words">
        {{ alert.text }}
      </span>
      <button
        type="button"
        class="self-start flex items-center gap-1 h-7 px-2 rounded-md bg-n-amber-9/15 hover:bg-n-amber-9/25 text-label-small"
        @click="sendToCustomer(alert.text)"
      >
        <span class="i-lucide-send size-3.5" />
        {{ $t('HUBSOFT.ALERTS.SEND') }}
      </button>
    </div>
  </div>
</template>
