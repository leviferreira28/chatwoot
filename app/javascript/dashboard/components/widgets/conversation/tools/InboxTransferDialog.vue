<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// Moves the conversation to another inbox (another number or channel) with its history
const { t } = useI18n();
const store = useStore();
const inboxes = useMapGetter('inboxes/getUsableInboxes');

const dialogRef = ref(null);
const conversation = ref(null);
const inboxId = ref(null);
const isSaving = ref(false);

const options = computed(() =>
  inboxes.value.filter(inbox => inbox.id !== conversation.value?.inbox_id)
);

const open = chat => {
  conversation.value = chat;
  inboxId.value = null;
  dialogRef.value.open();
};

const transfer = async () => {
  isSaving.value = true;
  try {
    await ConversationToolsAPI.transferInbox(
      conversation.value.id,
      inboxId.value
    );
    await store.dispatch('getConversation', conversation.value.id);
    useAlert(t('CONVERSATION_TOOLS.INBOX_TRANSFER.DONE'));
    dialogRef.value.close();
  } catch (error) {
    useAlert(
      error?.response?.data?.error ||
        t('CONVERSATION_TOOLS.INBOX_TRANSFER.ERROR')
    );
  } finally {
    isSaving.value = false;
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('CONVERSATION_TOOLS.INBOX_TRANSFER.TITLE')"
    :description="$t('CONVERSATION_TOOLS.INBOX_TRANSFER.DESCRIPTION')"
    :confirm-button-label="$t('CONVERSATION_TOOLS.INBOX_TRANSFER.CONFIRM')"
    :disable-confirm-button="!inboxId"
    :is-loading="isSaving"
    width="md"
    @confirm="transfer"
  >
    <select v-model="inboxId" class="!mb-0">
      <option :value="null" disabled>
        {{ $t('CONVERSATION_TOOLS.INBOX_TRANSFER.PICK') }}
      </option>
      <option v-for="inbox in options" :key="inbox.id" :value="inbox.id">
        {{ inbox.name }}
      </option>
    </select>
  </Dialog>
</template>
