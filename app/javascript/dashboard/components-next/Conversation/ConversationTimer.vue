<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { useNow } from '@vueuse/core';
import { useAlert } from 'dashboard/composables';
import { copyTextToClipboard } from 'shared/helpers/clipboard';
import {
  conversationProtocol,
  formatElapsed,
} from 'dashboard/helper/conversationTimer';

// Elapsed time since the conversation started, ticking every second, and its
// protocol number (click to copy) for the agent to give the customer
const props = defineProps({
  chat: {
    type: Object,
    required: true,
  },
});

const { t } = useI18n();
const now = useNow({ interval: 1000 });

const elapsed = computed(() =>
  formatElapsed(now.value.getTime() / 1000 - (props.chat.created_at || 0))
);
const protocol = computed(() => conversationProtocol(props.chat));

const copyProtocol = async () => {
  await copyTextToClipboard(protocol.value);
  useAlert(t('CONVERSATION_TIMER.PROTOCOL_COPIED'));
};
</script>

<template>
  <div class="hidden lg:flex items-center gap-3 text-label-small">
    <span
      v-tooltip.bottom="$t('CONVERSATION_TIMER.ELAPSED')"
      class="flex items-center gap-1 px-2 py-1 rounded-md bg-n-alpha-2 text-n-slate-12 tabular-nums"
    >
      <span class="i-lucide-timer size-3.5 text-n-slate-11" />
      {{ elapsed }}
    </span>
    <button
      v-if="protocol"
      v-tooltip.bottom="$t('CONVERSATION_TIMER.COPY_PROTOCOL')"
      type="button"
      class="flex flex-col items-start leading-tight text-n-slate-11 hover:text-n-slate-12"
      @click="copyProtocol"
    >
      <span>{{ $t('CONVERSATION_TIMER.PROTOCOL') }}</span>
      <span class="text-n-slate-12 tabular-nums">{{ protocol }}</span>
    </button>
  </div>
</template>
