<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useStore } from 'dashboard/composables/store';
import { copyTextToClipboard } from 'shared/helpers/clipboard';
import { conversationProtocol } from 'dashboard/helper/conversationTimer';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// The conversation's protocol number in the "Atendimento" card of the contact panel: click
// to copy it, or send it to the customer after confirming. It also goes out by itself when
// the conversation is closed, so this is for when the customer asks for it earlier.
const props = defineProps({
  chat: {
    type: Object,
    required: true,
  },
});

const { t } = useI18n();
const store = useStore();
const sendDialogRef = ref(null);

const protocol = computed(() => conversationProtocol(props.chat));
const protocolMessage = computed(() =>
  t('CONVERSATION_TIMER.PROTOCOL_MESSAGE', { protocol: protocol.value })
);

const copyProtocol = async () => {
  await copyTextToClipboard(protocol.value);
  useAlert(t('CONVERSATION_TIMER.PROTOCOL_COPIED'));
};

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
  <template v-if="protocol">
    <span class="text-n-slate-10">{{ $t('CONVERSATION_TIMER.PROTOCOL') }}</span>
    <span class="flex items-center min-w-0 gap-1">
      <button
        v-tooltip.top="$t('CONVERSATION_TIMER.COPY_PROTOCOL')"
        type="button"
        class="flex items-center gap-1 min-w-0 text-n-slate-12 tabular-nums cursor-copy hover:text-n-blue-11"
        @click="copyProtocol"
      >
        <span class="truncate">{{ protocol }}</span>
        <span class="i-lucide-copy size-3 shrink-0 text-n-slate-10" />
      </button>
      <button
        v-tooltip.top="$t('CONVERSATION_TIMER.SEND_PROTOCOL_HINT')"
        type="button"
        class="flex items-center gap-1 ms-auto px-1.5 py-px rounded-md text-n-blue-11 hover:bg-n-blue-9/10"
        @click="sendDialogRef.open()"
      >
        <span class="i-lucide-send size-3" />
        {{ $t('CONVERSATION_TIMER.SEND_PROTOCOL') }}
      </button>
    </span>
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
  </template>
</template>
