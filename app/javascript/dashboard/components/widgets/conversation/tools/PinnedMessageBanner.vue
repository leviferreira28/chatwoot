<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import Icon from 'dashboard/components-next/icon/Icon.vue';

// The message pinned at the top of the conversation, for every agent
const { t } = useI18n();
const store = useStore();
const currentChat = useMapGetter('getSelectedChat');

const pinnedId = computed(
  () => currentChat.value?.additional_attributes?.pinned_message_id
);
const pinnedMessage = computed(() =>
  (currentChat.value?.messages || []).find(
    message => message.id === pinnedId.value
  )
);

// Scrolls to the pinned message and highlights it, like WhatsApp
const jump = () => {
  emitter.emit(BUS_EVENTS.SCROLL_TO_MESSAGE, { messageId: pinnedId.value });
  const element = document.getElementById(`message${pinnedId.value}`);
  element?.classList.add('bg-n-alpha-2');
  setTimeout(() => element?.classList.remove('bg-n-alpha-2'), 2000);
};

const unpin = async () => {
  const conversationId = currentChat.value.id;
  try {
    const { data } = await ConversationToolsAPI.markMessage(conversationId, {
      messageId: pinnedId.value,
      kind: 'pin',
      active: false,
    });
    store.dispatch('mergeConversationAdditionalAttributes', {
      conversationId,
      attributes: data,
    });
  } catch (error) {
    useAlert(t('CONVERSATION_TOOLS.MESSAGE.MARK_ERROR'));
  }
};
</script>

<template>
  <div
    v-if="pinnedId"
    class="flex items-center gap-2 px-4 py-1.5 border-b border-n-weak bg-n-solid-2"
  >
    <Icon
      icon="i-ri-pushpin-2-fill"
      class="size-4 text-n-brand flex-shrink-0"
    />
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
