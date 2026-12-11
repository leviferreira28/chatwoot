<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { emitter } from 'shared/helpers/mitt';
import { useMapGetter } from 'dashboard/composables/store';
import { useConversationQueueActions } from 'dashboard/composables/useConversationQueueActions';
import { useSoftphone } from 'dashboard/composables/useSoftphone';
import { sipDialNumber, whatsappDialNumber } from 'dashboard/helper/softphone';
import { CONVERSATION_TOOL_EVENT, CONVERSATION_TOOLS } from './events';
import TransferConversationDialog from '../TransferConversationDialog.vue';
import ConversationMessageSearch from './ConversationMessageSearch.vue';

// Shortcuts in the conversation header, like ZPRO's: search the messages, call the
// customer, return to the queue, transfer, hand to the bot and schedule a message
const props = defineProps({
  conversation: { type: Object, required: true },
});

const { t } = useI18n();
const { returnToQueue, handToBot } = useConversationQueueActions();
const { isRegistered, call } = useSoftphone();
const getInbox = useMapGetter('inboxes/getInbox');
const transferRef = ref(null);
const showSearch = ref(false);
const showCallMenu = ref(false);

const customerPhone = computed(
  () => props.conversation.meta?.sender?.phone_number || ''
);
const channelNumber = computed(() => {
  const inbox = getInbox.value(props.conversation.inbox_id) || {};
  return inbox.phone_number || inbox.whatsapp_qr_phone_number || '';
});
// Ways to call the customer through the agent's extension: the phone line, and the
// customer's WhatsApp through the PBX route of this conversation's channel
const callOptions = computed(() =>
  [
    {
      key: 'CALL_PHONE',
      label: t('HEADER_QUICK_ACTIONS.CALL_PHONE'),
      icon: 'i-lucide-phone',
      number: sipDialNumber(customerPhone.value),
    },
    {
      key: 'CALL_WHATSAPP',
      label: t('HEADER_QUICK_ACTIONS.CALL_WHATSAPP'),
      icon: 'i-ri-whatsapp-line',
      number: whatsappDialNumber(customerPhone.value, channelNumber.value),
    },
  ].filter(option => option.number)
);
const canCall = computed(
  () => isRegistered.value && callOptions.value.length > 0
);

const dial = number => {
  showCallMenu.value = false;
  call(number);
};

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
  <div class="relative flex items-center gap-0.5">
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
    <div
      v-if="canCall"
      v-on-clickaway="() => (showCallMenu = false)"
      class="relative"
    >
      <button
        v-tooltip.bottom="$t('HEADER_QUICK_ACTIONS.CALL')"
        type="button"
        class="grid place-content-center size-8 rounded-lg text-n-teal-11 hover:bg-n-alpha-2"
        :aria-label="$t('HEADER_QUICK_ACTIONS.CALL')"
        @click="showCallMenu = !showCallMenu"
      >
        <span class="size-4 i-lucide-phone-outgoing" />
      </button>
      <div
        v-if="showCallMenu"
        class="absolute z-20 top-full mt-1 end-0 flex flex-col gap-0.5 p-1 min-w-56 rounded-xl border border-n-weak bg-n-solid-2 shadow-lg"
      >
        <button
          v-for="option in callOptions"
          :key="option.key"
          type="button"
          class="flex items-center gap-2 px-2 py-1.5 rounded-lg text-sm text-start text-n-slate-12 hover:bg-n-alpha-2"
          @click="dial(option.number)"
        >
          <span class="size-4 flex-shrink-0" :class="option.icon" />
          <span class="flex flex-col">
            {{ option.label }}
            <span class="text-label-small text-n-slate-11 tabular-nums">
              {{ option.number }}
            </span>
          </span>
        </button>
      </div>
    </div>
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
