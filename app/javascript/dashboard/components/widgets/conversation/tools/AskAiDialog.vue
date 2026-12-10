<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// Asks the copilot about one message (what the customer means, how to answer)
const { t } = useI18n();

const dialogRef = ref(null);
const conversationId = ref(null);
const message = ref(null);
const question = ref('');
const answer = ref('');
const error = ref('');
const isLoading = ref(false);

const open = (chat, target) => {
  conversationId.value = chat.id;
  message.value = target;
  question.value = t('CONVERSATION_TOOLS.ASK_AI.DEFAULT_QUESTION');
  answer.value = '';
  error.value = '';
  dialogRef.value.open();
};

const ask = async () => {
  isLoading.value = true;
  error.value = '';
  try {
    const { data } = await ConversationToolsAPI.askAi(conversationId.value, {
      messageId: message.value.id,
      question: question.value.trim(),
    });
    answer.value = data.message;
  } catch (requestError) {
    error.value =
      requestError?.response?.data?.error ||
      t('CONVERSATION_TOOLS.ASK_AI.ERROR');
  } finally {
    isLoading.value = false;
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('CONVERSATION_TOOLS.ASK_AI.TITLE')"
    :confirm-button-label="$t('CONVERSATION_TOOLS.ASK_AI.ASK')"
    :disable-confirm-button="!question.trim()"
    :is-loading="isLoading"
    width="lg"
    @confirm="ask"
  >
    <div class="flex flex-col gap-3">
      <blockquote
        class="m-0 p-2 text-sm rounded-lg bg-n-alpha-1 text-n-slate-11 line-clamp-4"
      >
        {{ message?.content }}
      </blockquote>
      <textarea v-model="question" rows="2" class="!mb-0" />
      <p
        v-if="answer"
        class="mb-0 p-3 text-sm rounded-lg bg-n-brand/10 text-n-slate-12 whitespace-pre-wrap"
      >
        {{ answer }}
      </p>
      <p v-if="error" class="mb-0 text-sm text-n-ruby-11">{{ error }}</p>
    </div>
  </Dialog>
</template>
