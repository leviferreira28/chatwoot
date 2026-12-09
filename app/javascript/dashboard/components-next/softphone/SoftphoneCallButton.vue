<script setup>
import { useSoftphone } from 'dashboard/composables/useSoftphone';
import Button from 'dashboard/components-next/button/Button.vue';

// Calls a number through the agent's PBX extension; hidden while the phone is offline
const props = defineProps({
  phone: {
    type: String,
    default: '',
  },
  label: {
    type: String,
    default: '',
  },
});

const { isRegistered, call } = useSoftphone();
</script>

<template>
  <span class="inline-flex">
    <Button
      v-if="phone && isRegistered"
      v-tooltip.top="label ? null : $t('SOFTPHONE.CALL_CONTACT')"
      :label="label"
      icon="i-lucide-phone-outgoing"
      teal
      :faded="!label"
      :ghost="!label"
      xs
      @click.stop="call(props.phone)"
    />
  </span>
</template>
