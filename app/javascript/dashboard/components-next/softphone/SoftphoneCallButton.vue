<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { useSoftphone } from 'dashboard/composables/useSoftphone';
import { useCustomerCall } from 'dashboard/composables/useCustomerCall';
import Button from 'dashboard/components-next/button/Button.vue';

// Calls a customer through the agent's PBX extension. When a channel has the PBX route to
// the customers' WhatsApp, the agent first picks the phone line or WhatsApp
// (CustomerCallDialog); in a conversation only its channel counts. Shown to agents with an
// extension, disabled while it is offline.
const props = defineProps({
  phone: {
    type: String,
    default: '',
  },
  label: {
    type: String,
    default: '',
  },
  // Channel of the conversation; without one, every channel with a route is offered
  inboxId: {
    type: Number,
    default: null,
  },
  // The conversation the call is about: an unanswered call is noted in it
  conversationId: {
    type: Number,
    default: null,
  },
  // Icon button of the conversation header, in the style of its other shortcuts
  header: {
    type: Boolean,
    default: false,
  },
});

const { t } = useI18n();
const { isConfigured, isRegistered } = useSoftphone();
const { callOptions, requestCall } = useCustomerCall();

const canCall = computed(
  () => callOptions(props.phone, { inboxId: props.inboxId }).length > 0
);
const tooltip = computed(() =>
  isRegistered.value
    ? t('SOFTPHONE.CALL_CONTACT')
    : t('SOFTPHONE.STATUS.DISCONNECTED')
);

const onClick = () => {
  if (!isRegistered.value) return;
  requestCall(props.phone, {
    inboxId: props.inboxId,
    conversationId: props.conversationId,
  });
};
</script>

<template>
  <span class="relative inline-flex">
    <template v-if="isConfigured && canCall">
      <button
        v-if="header"
        v-tooltip.bottom="tooltip"
        type="button"
        class="grid place-content-center size-8 rounded-lg text-n-teal-11 hover:bg-n-alpha-2 disabled:opacity-40 disabled:cursor-not-allowed"
        :disabled="!isRegistered"
        :aria-label="tooltip"
        @click.stop="onClick"
      >
        <span class="size-4 i-lucide-phone-outgoing" />
      </button>
      <Button
        v-else
        v-tooltip.top="label ? null : tooltip"
        :label="label"
        icon="i-lucide-phone-outgoing"
        teal
        :faded="!label"
        :ghost="!label"
        :disabled="!isRegistered"
        xs
        @click.stop="onClick"
      />
    </template>
  </span>
</template>
