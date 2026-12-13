<script setup>
import { computed, nextTick, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useReturnToQueue } from 'dashboard/composables/useReturnToQueue';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';

// "Devolver": the conversation leaves its agent and goes back to the queue. The reason is
// required and goes to the "Devoluções" report. A conversation nobody has (from the bot)
// goes back without asking.
const REASON_MAX_LENGTH = 200;

const { t } = useI18n();
const { pendingConversation, clearRequest } = useReturnToQueue();

const dialogRef = ref(null);
const reason = ref('');
const isSaving = ref(false);

const trimmedReason = computed(() => reason.value.trim());

const sendBack = async (conversation, reasonText) => {
  await ConversationToolsAPI.returnToQueue(conversation.id, reasonText);
  useAlert(t('CONVERSATION_TOOLS.MENU.RETURNED_TO_QUEUE'));
};

const returnWithoutAgent = async conversation => {
  try {
    await sendBack(conversation);
  } catch (error) {
    useAlert(t('CONVERSATION_TOOLS.MENU.RETURN_TO_QUEUE_ERROR'));
  } finally {
    clearRequest();
  }
};

watch(pendingConversation, async conversation => {
  if (!conversation) return;
  if (!conversation.meta?.assignee) {
    returnWithoutAgent(conversation);
    return;
  }
  reason.value = '';
  await nextTick();
  dialogRef.value.open();
});

const confirm = async () => {
  if (!trimmedReason.value) return;
  isSaving.value = true;
  try {
    await sendBack(pendingConversation.value, trimmedReason.value);
    dialogRef.value.close();
  } catch (error) {
    useAlert(
      error?.response?.data?.error ||
        t('CONVERSATION_TOOLS.MENU.RETURN_TO_QUEUE_ERROR')
    );
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('CONVERSATION_QUEUE.RETURN.TITLE')"
    :description="$t('CONVERSATION_QUEUE.RETURN.DESCRIPTION')"
    :confirm-button-label="$t('CONVERSATION_QUEUE.RETURN.CONFIRM')"
    :disable-confirm-button="!trimmedReason"
    :is-loading="isSaving"
    width="md"
    @confirm="confirm"
    @close="clearRequest"
  >
    <TextArea
      v-model="reason"
      :label="$t('CONVERSATION_QUEUE.RETURN.REASON')"
      :placeholder="$t('CONVERSATION_QUEUE.RETURN.PLACEHOLDER')"
      :max-length="REASON_MAX_LENGTH"
      show-character-count
      autofocus
    />
  </Dialog>
</template>
