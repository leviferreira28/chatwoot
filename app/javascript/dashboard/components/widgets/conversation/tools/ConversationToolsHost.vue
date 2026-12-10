<script setup>
import { computed, onMounted, onUnmounted, ref } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';
import { emitter } from 'shared/helpers/mitt';
import { CONVERSATION_TOOL_EVENT, CONVERSATION_TOOLS } from './events';
import InboxTransferDialog from './InboxTransferDialog.vue';
import ScheduleMessageDialog from './ScheduleMessageDialog.vue';
import InteractiveMessageDialog from './InteractiveMessageDialog.vue';
import ForwardDialog from './ForwardDialog.vue';
import AiLogDialog from './AiLogDialog.vue';
import AskAiDialog from './AskAiDialog.vue';
import StarredMessagesDialog from './StarredMessagesDialog.vue';
import CloseConversationDialog from '../CloseConversationDialog.vue';

// Holds the conversation tool dialogs once for the open conversation
const currentChat = useMapGetter('getSelectedChat');

const dialogs = {
  [CONVERSATION_TOOLS.INBOX_TRANSFER]: ref(null),
  [CONVERSATION_TOOLS.SCHEDULE]: ref(null),
  [CONVERSATION_TOOLS.INTERACTIVE]: ref(null),
  [CONVERSATION_TOOLS.FORWARD]: ref(null),
  [CONVERSATION_TOOLS.AI_LOG]: ref(null),
  [CONVERSATION_TOOLS.ASK_AI]: ref(null),
  [CONVERSATION_TOOLS.STARRED]: ref(null),
  [CONVERSATION_TOOLS.CLOSE]: ref(null),
};
const chat = computed(() => currentChat.value);

const setDialog = (tool, element) => {
  dialogs[tool].value = element;
};

const openTool = ({ tool, message = null }) => {
  const dialog = dialogs[tool]?.value;
  if (!dialog || !chat.value?.id) return;
  if (tool === CONVERSATION_TOOLS.FORWARD) {
    dialog.open(chat.value, message?.id);
  } else if (tool === CONVERSATION_TOOLS.ASK_AI) {
    dialog.open(chat.value, message);
  } else {
    dialog.open(chat.value);
  }
};

onMounted(() => emitter.on(CONVERSATION_TOOL_EVENT, openTool));
onUnmounted(() => emitter.off(CONVERSATION_TOOL_EVENT, openTool));
</script>

<template>
  <div class="contents">
    <InboxTransferDialog :ref="el => setDialog(CONVERSATION_TOOLS.INBOX_TRANSFER, el)" />
    <ScheduleMessageDialog :ref="el => setDialog(CONVERSATION_TOOLS.SCHEDULE, el)" />
    <InteractiveMessageDialog :ref="el => setDialog(CONVERSATION_TOOLS.INTERACTIVE, el)" />
    <ForwardDialog :ref="el => setDialog(CONVERSATION_TOOLS.FORWARD, el)" />
    <AiLogDialog :ref="el => setDialog(CONVERSATION_TOOLS.AI_LOG, el)" />
    <AskAiDialog :ref="el => setDialog(CONVERSATION_TOOLS.ASK_AI, el)" />
    <StarredMessagesDialog :ref="el => setDialog(CONVERSATION_TOOLS.STARRED, el)" />
    <CloseConversationDialog :ref="el => setDialog(CONVERSATION_TOOLS.CLOSE, el)" />
  </div>
</template>
