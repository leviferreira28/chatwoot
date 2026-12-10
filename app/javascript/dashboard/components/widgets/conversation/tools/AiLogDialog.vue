<script setup>
import { ref } from 'vue';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';

// What the AI agent did in the conversation, newest first (written by the n8n flow)
const KIND_ICONS = {
  step: 'i-lucide-footprints',
  tool: 'i-lucide-wrench',
  handoff: 'i-lucide-user-round-check',
  error: 'i-lucide-triangle-alert',
};

const dialogRef = ref(null);
const logs = ref([]);
const isLoading = ref(false);

const formatDate = value =>
  new Date(value).toLocaleString([], {
    dateStyle: 'short',
    timeStyle: 'medium',
  });
const hasDetails = log => Object.keys(log.details || {}).length > 0;

const open = async chat => {
  logs.value = [];
  dialogRef.value.open();
  isLoading.value = true;
  try {
    const { data } = await ConversationToolsAPI.aiLogs(chat.id);
    logs.value = data;
  } finally {
    isLoading.value = false;
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('CONVERSATION_TOOLS.AI_LOG.TITLE')"
    :show-confirm-button="false"
    :cancel-button-label="$t('CONVERSATION_TOOLS.CLOSE')"
    width="lg"
  >
    <p v-if="!isLoading && !logs.length" class="mb-0 text-n-slate-11">
      {{ $t('CONVERSATION_TOOLS.AI_LOG.EMPTY') }}
    </p>
    <ol class="flex flex-col gap-2 max-h-[60vh] overflow-y-auto">
      <li
        v-for="log in logs"
        :key="log.id"
        class="flex gap-3 p-2 rounded-lg"
        :class="log.kind === 'error' ? 'bg-n-ruby-2' : 'bg-n-alpha-1'"
      >
        <Icon
          :icon="KIND_ICONS[log.kind]"
          class="size-4 mt-0.5 flex-shrink-0"
          :class="log.kind === 'error' ? 'text-n-ruby-11' : 'text-n-slate-11'"
        />
        <div class="flex flex-col flex-1 min-w-0 gap-1">
          <div class="flex items-baseline justify-between gap-2">
            <span class="text-sm font-medium text-n-slate-12">
              {{ log.title }}
            </span>
            <span class="text-xs text-n-slate-10 flex-shrink-0">
              {{ formatDate(log.created_at) }}
            </span>
          </div>
          <pre
            v-if="hasDetails(log)"
            class="m-0 p-2 text-xs rounded-md bg-n-alpha-2 text-n-slate-11 whitespace-pre-wrap break-all"
            >{{ JSON.stringify(log.details, null, 2) }}</pre
          >
        </div>
      </li>
    </ol>
  </Dialog>
</template>
