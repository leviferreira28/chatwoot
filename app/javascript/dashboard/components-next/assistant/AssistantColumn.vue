<script setup>
import { ref } from 'vue';
import { isAssistantColumnOpen } from 'dashboard/composables/useAssistant';
import AssistantChat from './AssistantChat.vue';

// The assistant's own column at the right of the conversation, beside the customer panel
defineProps({
  conversationId: { type: [Number, String], required: true },
});

const isExpanded = ref(false);
</script>

<template>
  <aside
    class="flex flex-shrink-0 h-full ltr:border-l rtl:border-r border-n-weak transition-[width] duration-200"
    :class="isExpanded ? 'w-[36rem]' : 'w-[22rem]'"
  >
    <AssistantChat
      :key="conversationId"
      :conversation-id="conversationId"
      :is-expanded="isExpanded"
      @toggle-expand="isExpanded = !isExpanded"
      @close="isAssistantColumnOpen = false"
    />
  </aside>
</template>
