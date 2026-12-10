<script setup>
import { computed } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { useMapGetter } from 'dashboard/composables/store';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import Icon from 'dashboard/components-next/icon/Icon.vue';

// The message pinned at the top of the conversation, for every agent
const route = useRoute();
const router = useRouter();
const currentChat = useMapGetter('getSelectedChat');

const pinnedId = computed(
  () => currentChat.value?.additional_attributes?.pinned_message_id
);
const pinnedMessage = computed(() =>
  (currentChat.value?.messages || []).find(
    message => message.id === pinnedId.value
  )
);

const jump = () => {
  router.replace({
    ...route,
    query: { ...route.query, messageId: pinnedId.value },
  });
};

const unpin = () => {
  ConversationToolsAPI.markMessage(currentChat.value.id, {
    messageId: pinnedId.value,
    kind: 'pin',
    active: false,
  });
};
</script>

<template>
  <div
    v-if="pinnedId"
    class="flex items-center gap-2 px-4 py-1.5 border-b border-n-weak bg-n-solid-2"
  >
    <Icon icon="i-ri-pushpin-2-fill" class="size-4 text-n-brand flex-shrink-0" />
    <button
      type="button"
      class="flex-1 min-w-0 text-sm text-start truncate text-n-slate-12"
      @click="jump"
    >
      {{ pinnedMessage?.content || $t('CONVERSATION_TOOLS.MESSAGE.PINNED') }}
    </button>
    <button
      type="button"
      class="flex text-n-slate-10 hover:text-n-slate-12"
      :title="$t('CONVERSATION_TOOLS.MESSAGE.UNPIN')"
      @click="unpin"
    >
      <Icon icon="i-lucide-x" class="size-4" />
    </button>
  </div>
</template>
