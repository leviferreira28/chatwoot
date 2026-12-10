<script setup>
import { computed, ref } from 'vue';
import { useRouter, useRoute } from 'vue-router';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// The starred messages of the conversation; clicking one jumps to it
const router = useRouter();
const route = useRoute();

const dialogRef = ref(null);
const conversation = ref(null);

const starred = computed(() => {
  const ids = conversation.value?.additional_attributes?.starred_message_ids || [];
  const messages = conversation.value?.messages || [];
  return ids.map(id => ({
    id,
    message: messages.find(message => message.id === id),
  }));
});

const open = chat => {
  conversation.value = chat;
  dialogRef.value.open();
};

const jump = id => {
  dialogRef.value.close();
  router.replace({ ...route, query: { ...route.query, messageId: id } });
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('CONVERSATION_TOOLS.STARRED.TITLE')"
    :show-confirm-button="false"
    :cancel-button-label="$t('CONVERSATION_TOOLS.CLOSE')"
    width="md"
  >
    <p v-if="!starred.length" class="mb-0 text-n-slate-11">
      {{ $t('CONVERSATION_TOOLS.STARRED.EMPTY') }}
    </p>
    <div class="flex flex-col gap-1 max-h-[60vh] overflow-y-auto">
      <button
        v-for="item in starred"
        :key="item.id"
        type="button"
        class="p-2 text-sm text-start rounded-lg bg-n-alpha-1 hover:bg-n-alpha-2 text-n-slate-12"
        @click="jump(item.id)"
      >
        <span class="line-clamp-3 break-words">
          {{
            item.message?.content ||
            $t('CONVERSATION_TOOLS.STARRED.NOT_LOADED', { id: item.id })
          }}
        </span>
      </button>
    </div>
  </Dialog>
</template>
