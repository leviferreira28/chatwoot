<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useNow } from '@vueuse/core';
import { useAlert } from 'dashboard/composables';
import { useStore } from 'dashboard/composables/store';
import { copyTextToClipboard } from 'shared/helpers/clipboard';
import {
  conversationProtocol,
  formatElapsed,
  whatsappWindowState,
  WINDOW_LEVELS,
} from 'dashboard/helper/conversationTimer';
import { MESSAGE_TYPE } from 'shared/constants/messages';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// Elapsed time since the conversation started, ticking every second, and its
// protocol number, which the agent copies or sends to the customer after confirming. On official
// WhatsApp channels it also counts down Meta's 24 hour window. The header shows the
// elapsed time and the protocol; the reply box shows the window, where the agent writes.
const props = defineProps({
  chat: {
    type: Object,
    required: true,
  },
  part: {
    type: String,
    required: true,
    validator: value => ['header', 'window'].includes(value),
  },
});

const { t } = useI18n();
const now = useNow({ interval: 1000 });

const elapsed = computed(() =>
  formatElapsed(now.value.getTime() / 1000 - (props.chat.created_at || 0))
);
const DAY_SECONDS = 86400;
const WINDOW_CLASSES = {
  [WINDOW_LEVELS.OK]: 'bg-n-teal-3 text-n-teal-11',
  [WINDOW_LEVELS.WARNING]: 'bg-n-amber-3 text-n-amber-11',
  [WINDOW_LEVELS.CRITICAL]: 'bg-n-ruby-3 text-n-ruby-11',
};

// The server sends when the window ends; a customer message received since then reopens it
const windowEndsAt = computed(() => {
  const endsAt = props.chat.whatsapp_window_ends_at;
  if (!endsAt) return null;
  const lastIncoming = (props.chat.messages || [])
    .filter(message => message.message_type === MESSAGE_TYPE.INCOMING)
    .reduce((latest, message) => Math.max(latest, message.created_at || 0), 0);
  return Math.max(endsAt, lastIncoming ? lastIncoming + DAY_SECONDS : 0);
});
const whatsappWindow = computed(() =>
  whatsappWindowState(windowEndsAt.value, now.value.getTime() / 1000)
);

const protocol = computed(() => conversationProtocol(props.chat));

const copyProtocol = async () => {
  await copyTextToClipboard(protocol.value);
  useAlert(t('CONVERSATION_TIMER.PROTOCOL_COPIED'));
};

// Sends the protocol to the customer, after the agent confirms the text
const store = useStore();
const sendDialogRef = ref(null);
const protocolMessage = computed(() =>
  t('CONVERSATION_TIMER.PROTOCOL_MESSAGE', { protocol: protocol.value })
);

const sendProtocol = () => {
  store.dispatch('createPendingMessageAndSend', {
    conversationId: props.chat.id,
    message: protocolMessage.value,
    private: false,
  });
  sendDialogRef.value.close();
  useAlert(t('CONVERSATION_TIMER.PROTOCOL_SENT'));
};
</script>

<template>
  <span
    v-if="part === 'window' && whatsappWindow"
    v-tooltip.top="$t('CONVERSATION_TIMER.WINDOW_HINT')"
    class="hidden lg:flex shrink-0 items-center gap-1 px-2 py-0.5 rounded-md whitespace-nowrap tabular-nums text-label-small"
    :class="WINDOW_CLASSES[whatsappWindow.level]"
  >
    <span class="i-lucide-hourglass size-3.5" />
    {{
      whatsappWindow.closed
        ? $t('CONVERSATION_TIMER.WINDOW_CLOSED')
        : $t('CONVERSATION_TIMER.WINDOW', {
            time: formatElapsed(whatsappWindow.remaining),
          })
    }}
  </span>
  <div
    v-else-if="part === 'header'"
    class="hidden lg:flex items-center gap-3 text-label-small"
  >
    <span
      v-tooltip.bottom="$t('CONVERSATION_TIMER.ELAPSED')"
      class="flex items-center gap-1 px-2 py-1 rounded-md bg-n-alpha-2 text-n-slate-12 tabular-nums"
    >
      <span class="i-lucide-timer size-3.5 text-n-slate-11" />
      {{ elapsed }}
    </span>
    <!-- One block: click the number to copy it, or send it to the customer -->
    <div
      v-if="protocol"
      class="flex items-stretch rounded-lg outline outline-1 outline-n-weak"
    >
      <button
        v-tooltip.bottom="$t('CONVERSATION_TIMER.COPY_PROTOCOL')"
        type="button"
        class="flex flex-col items-start px-2 py-0.5 leading-tight rounded-s-lg text-n-slate-11 cursor-copy hover:bg-n-alpha-3 hover:shadow-sm transition-colors"
        @click="copyProtocol"
      >
        <span>{{ $t('CONVERSATION_TIMER.PROTOCOL') }}</span>
        <span class="text-n-slate-12 tabular-nums">{{ protocol }}</span>
      </button>
      <button
        v-tooltip.bottom="$t('CONVERSATION_TIMER.SEND_PROTOCOL_HINT')"
        type="button"
        class="flex items-center gap-1 px-2 border-s border-n-weak rounded-e-lg text-n-blue-11 hover:bg-n-blue-9/10 hover:shadow-sm transition-colors"
        @click="sendDialogRef.open()"
      >
        <span class="i-lucide-send size-3.5" />
        <span>{{ $t('CONVERSATION_TIMER.SEND_PROTOCOL') }}</span>
      </button>
    </div>
    <Dialog
      ref="sendDialogRef"
      :title="$t('CONVERSATION_TIMER.SEND_PROTOCOL_TITLE')"
      :description="$t('CONVERSATION_TIMER.SEND_PROTOCOL_DESCRIPTION')"
      :confirm-button-label="$t('CONVERSATION_TIMER.SEND_PROTOCOL_CONFIRM')"
      @confirm="sendProtocol"
    >
      <p
        class="mb-0 px-3 py-2 rounded-lg bg-n-alpha-2 text-body-main text-n-slate-12 whitespace-pre-wrap"
      >
        {{ protocolMessage }}
      </p>
    </Dialog>
  </div>
</template>
