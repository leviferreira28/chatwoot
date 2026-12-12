<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import { useAccount } from 'dashboard/composables/useAccount';
import { MESSAGE_TYPE } from 'shared/constants/messages';
import {
  greetingPeriod,
  renderStandardMessage,
} from 'dashboard/helper/standardMessages';
import { conversationProtocol } from 'dashboard/helper/conversationTimer';

// "Enviar saudação": offered to the agent who took the conversation until they write to the
// customer. The greeting is never sent by itself; the pencil puts it in the editor first.
const props = defineProps({
  chat: { type: Object, required: true },
  isPrivate: { type: Boolean, default: false },
});

const emit = defineEmits(['send', 'edit']);

const { t } = useI18n();
// The account record with its settings; the login's account list has no settings
const { currentAccount } = useAccount();
const currentUser = useMapGetter('getCurrentUser');

const template = computed(
  () => currentAccount.value?.settings?.greeting_message || ''
);

const hasWrittenToCustomer = computed(() =>
  (props.chat.messages || []).some(
    message =>
      message.message_type === MESSAGE_TYPE.OUTGOING &&
      !message.private &&
      message.sender?.id === currentUser.value?.id
  )
);

const isVisible = computed(
  () =>
    Boolean(template.value) &&
    !props.isPrivate &&
    props.chat.status === 'open' &&
    props.chat.meta?.assignee?.id === currentUser.value?.id &&
    !hasWrittenToCustomer.value
);

const greetingText = () =>
  renderStandardMessage(template.value, {
    greeting: t(
      `STANDARD_MESSAGES.GREETINGS.${greetingPeriod(new Date().getHours())}`
    ),
    contactName: props.chat.meta?.sender?.name,
    protocol: conversationProtocol(props.chat),
    agentName: currentUser.value?.display_name || currentUser.value?.name,
  });
</script>

<template>
  <div v-if="isVisible" class="flex justify-end px-3 pt-2">
    <div
      class="flex items-center rounded-lg outline outline-1 outline-n-brand/40 bg-n-brand/10 text-n-brand"
    >
      <button
        type="button"
        class="flex items-center gap-1 h-7 ps-2.5 pe-2 text-label-small font-medium hover:bg-n-brand/10 rounded-s-lg"
        @click="emit('send', greetingText())"
      >
        <span class="i-lucide-hand size-3.5" />
        {{ $t('STANDARD_MESSAGES.SEND_GREETING') }}
      </button>
      <button
        v-tooltip.top="$t('STANDARD_MESSAGES.EDIT_GREETING')"
        type="button"
        class="grid place-content-center h-7 w-7 border-s border-n-brand/30 hover:bg-n-brand/10 rounded-e-lg"
        :aria-label="$t('STANDARD_MESSAGES.EDIT_GREETING')"
        @click="emit('edit', greetingText())"
      >
        <span class="i-lucide-pencil size-3.5" />
      </button>
    </div>
  </div>
</template>
