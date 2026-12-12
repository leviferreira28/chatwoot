<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { useNow } from '@vueuse/core';
import { useAlert } from 'dashboard/composables';
import { copyTextToClipboard } from 'shared/helpers/clipboard';
import {
  conversationProtocol,
  formatElapsed,
  whatsappWindowState,
  WINDOW_LEVELS,
} from 'dashboard/helper/conversationTimer';
import { MESSAGE_TYPE } from 'shared/constants/messages';

// Elapsed time since the conversation started, ticking every second, and its
// protocol number (click to copy) for the agent to give the customer. On official
// WhatsApp channels it also counts down Meta's 24 hour window. The header shows the
// protocol and the reply box the two clocks, where the agent looks while writing.
const props = defineProps({
  chat: {
    type: Object,
    required: true,
  },
  part: {
    type: String,
    required: true,
    validator: value => ['clocks', 'protocol'].includes(value),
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
</script>

<template>
  <div
    v-if="part === 'clocks'"
    class="hidden md:flex items-center gap-1.5 text-label-small"
  >
    <span
      v-tooltip.top="$t('CONVERSATION_TIMER.ELAPSED')"
      class="flex items-center gap-1 px-2 py-0.5 rounded-md bg-n-alpha-2 text-n-slate-12 tabular-nums"
    >
      <span class="i-lucide-timer size-3.5 text-n-slate-11" />
      {{ elapsed }}
    </span>
    <span
      v-if="whatsappWindow"
      v-tooltip.top="$t('CONVERSATION_TIMER.WINDOW_HINT')"
      class="flex items-center gap-1 px-2 py-0.5 rounded-md tabular-nums"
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
  </div>
  <button
    v-else-if="protocol"
    v-tooltip.bottom="$t('CONVERSATION_TIMER.COPY_PROTOCOL')"
    type="button"
    class="hidden lg:flex flex-col items-start leading-tight text-label-small text-n-slate-11 hover:text-n-slate-12"
    @click="copyProtocol"
  >
    <span>{{ $t('CONVERSATION_TIMER.PROTOCOL') }}</span>
    <span class="text-n-slate-12 tabular-nums">{{ protocol }}</span>
  </button>
</template>
