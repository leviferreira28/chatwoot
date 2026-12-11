<script setup>
import { computed, ref } from 'vue';
import { emitter } from 'shared/helpers/mitt';
import { useMapGetter } from 'dashboard/composables/store';
import { useConversationQueueActions } from 'dashboard/composables/useConversationQueueActions';
import SoftphoneCallButton from 'dashboard/components-next/softphone/SoftphoneCallButton.vue';
import { CONVERSATION_TOOL_EVENT, CONVERSATION_TOOLS } from './events';
import TransferConversationDialog from '../TransferConversationDialog.vue';
import ConversationMessageSearch from './ConversationMessageSearch.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';

// Shortcuts in the conversation header, like ZPRO's: search the messages, call the
// customer, return to the queue, transfer, hand to the bot and schedule a message
const props = defineProps({
  conversation: { type: Object, required: true },
});

const { returnToQueue, handToBot, canHandToBot } =
  useConversationQueueActions();
const transferRef = ref(null);
const showSearch = ref(false);

const isOpen = computed(() => props.conversation.status !== 'resolved');
const customerPhone = computed(
  () => props.conversation.meta?.sender?.phone_number || ''
);
const inboxGetter = useMapGetter('inboxes/getInbox');
const whatsappCallRoute = computed(
  () =>
    inboxGetter.value(props.conversation.inbox_id)?.whatsapp_call_route || ''
);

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
      visible:
        canHandToBot.value &&
        isOpen.value &&
        props.conversation.status !== 'pending',
      run: () => handToBot(props.conversation),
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
  <div class="relative flex items-center gap-0.5" data-tour="header-actions">
    <button
      v-tooltip.bottom="$t('HEADER_QUICK_ACTIONS.SEARCH')"
      type="button"
      class="grid place-content-center size-8 rounded-lg text-n-slate-11 hover:text-n-slate-12 hover:bg-n-alpha-2"
      :class="{ 'bg-n-alpha-2 text-n-slate-12': showSearch }"
      :aria-label="$t('HEADER_QUICK_ACTIONS.SEARCH')"
      @click="showSearch = !showSearch"
    >
      <span class="size-4 i-lucide-search" />
    </button>
    <SoftphoneCallButton
      :phone="customerPhone"
      :whatsapp-route="whatsappCallRoute"
      header
    />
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
    <HelpTip
      class="mx-1"
      :title="$t('HELP_TIP.HEADER.TITLE')"
      :text="$t('HELP_TIP.HEADER.TEXT')"
    />
    <ConversationMessageSearch
      v-if="showSearch"
      :conversation-id="conversation.id"
      @close="showSearch = false"
    />
    <TransferConversationDialog
      ref="transferRef"
      :conversation="conversation"
    />
  </div>
</template>
