<script setup>
import { computed, ref } from 'vue';
import { emitter } from 'shared/helpers/mitt';
import { useConversationQueueActions } from 'dashboard/composables/useConversationQueueActions';
import { CONVERSATION_TOOL_EVENT, CONVERSATION_TOOLS } from './events';
import TransferConversationDialog from '../TransferConversationDialog.vue';

// Shortcuts in the conversation header, like ZPRO's: return to the queue, transfer,
// hand to the bot, forward and schedule a message
const props = defineProps({
  conversation: { type: Object, required: true },
});

const { returnToQueue, handToBot } = useConversationQueueActions();
const transferRef = ref(null);

const isOpen = computed(() => props.conversation.status !== 'resolved');

const actions = computed(() =>
  [
    {
      key: 'RETURN_TO_QUEUE',
      icon: 'i-lucide-undo-2',
      visible: isOpen.value && !!props.conversation.meta?.assignee,
      run: () => returnToQueue(props.conversation),
    },
    {
      key: 'TRANSFER',
      icon: 'i-lucide-arrow-left-right',
      visible: isOpen.value,
      run: () => transferRef.value.open(),
    },
    {
      key: 'TO_BOT',
      icon: 'i-lucide-bot',
      visible: isOpen.value && props.conversation.status !== 'pending',
      run: () => handToBot(props.conversation),
    },
    {
      key: 'FORWARD',
      icon: 'i-lucide-share-2',
      visible: true,
      run: () =>
        emitter.emit(CONVERSATION_TOOL_EVENT, {
          tool: CONVERSATION_TOOLS.FORWARD,
        }),
    },
    {
      key: 'SCHEDULE',
      icon: 'i-lucide-calendar-clock',
      visible: isOpen.value,
      run: () =>
        emitter.emit(CONVERSATION_TOOL_EVENT, {
          tool: CONVERSATION_TOOLS.SCHEDULE,
        }),
    },
  ].filter(action => action.visible)
);
</script>

<template>
  <div class="flex items-center gap-0.5">
    <button
      v-for="action in actions"
      :key="action.key"
      v-tooltip.bottom="$t(`HEADER_QUICK_ACTIONS.${action.key}`)"
      type="button"
      class="grid place-content-center size-8 rounded-lg text-n-slate-11 hover:text-n-slate-12 hover:bg-n-alpha-2"
      :aria-label="$t(`HEADER_QUICK_ACTIONS.${action.key}`)"
      @click="action.run"
    >
      <span class="size-4" :class="action.icon" />
    </button>
    <TransferConversationDialog
      ref="transferRef"
      :conversation="conversation"
    />
  </div>
</template>
