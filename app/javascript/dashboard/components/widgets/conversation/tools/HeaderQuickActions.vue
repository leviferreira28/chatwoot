<script setup>
import { computed, ref } from 'vue';
import SoftphoneCallButton from 'dashboard/components-next/softphone/SoftphoneCallButton.vue';
import TransferConversationDialog from '../TransferConversationDialog.vue';
import ConversationMessageSearch from './ConversationMessageSearch.vue';
import { useConversationQueueActions } from 'dashboard/composables/useConversationQueueActions';

// Shortcuts of the conversation header, in the order of the conversation: search the
// messages, call the customer, transfer and return to the team's queue. The less used
// ones are in the ⋮ menu
const props = defineProps({
  conversation: { type: Object, required: true },
});

const transferRef = ref(null);
const showSearch = ref(false);

const isOpen = computed(() => props.conversation.status !== 'resolved');
const { returnToQueue } = useConversationQueueActions();
// Same rule as the ⋮ menu: an open conversation someone is handling
const canReturn = computed(
  () => isOpen.value && Boolean(props.conversation.meta?.assignee)
);
const customerPhone = computed(
  () => props.conversation.meta?.sender?.phone_number || ''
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
      :inbox-id="conversation.inbox_id"
      :conversation-id="conversation.id"
      header
    />
    <button
      v-if="isOpen"
      v-tooltip.bottom="$t('HEADER_QUICK_ACTIONS.TRANSFER')"
      type="button"
      class="grid place-content-center size-8 rounded-lg text-n-slate-11 hover:text-n-slate-12 hover:bg-n-alpha-2"
      :aria-label="$t('HEADER_QUICK_ACTIONS.TRANSFER')"
      @click="transferRef.open()"
    >
      <span class="size-4 i-lucide-arrow-left-right" />
    </button>
    <button
      v-if="canReturn"
      v-tooltip.bottom="$t('HEADER_QUICK_ACTIONS.RETURN_TO_QUEUE')"
      type="button"
      class="grid place-content-center size-8 rounded-lg text-n-slate-11 hover:text-n-slate-12 hover:bg-n-alpha-2"
      :aria-label="$t('HEADER_QUICK_ACTIONS.RETURN_TO_QUEUE')"
      @click="returnToQueue(conversation)"
    >
      <span class="size-4 i-lucide-undo-2" />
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
