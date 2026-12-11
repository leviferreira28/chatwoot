<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { exportConversationPdf } from 'dashboard/helper/conversationExport';
import Button from 'dashboard/components-next/button/Button.vue';

// Saves the whole conversation as PDF through the print dialog
const props = defineProps({
  conversation: { type: Object, required: true },
  contactName: { type: String, default: '' },
});

const { t } = useI18n();
const isExporting = ref(false);

const exportPdf = async () => {
  isExporting.value = true;
  try {
    await exportConversationPdf({
      conversationId: props.conversation.id,
      title: t('CONVERSATION_PDF.TITLE', { id: props.conversation.id }),
      subtitle: props.contactName,
      contactName: props.contactName,
      labels: {
        agent: t('CONVERSATION_PDF.AGENT'),
        note: t('CONVERSATION_PDF.NOTE'),
      },
    });
  } catch (error) {
    useAlert(t('CONVERSATION_PDF.ERROR'));
  } finally {
    isExporting.value = false;
  }
};
</script>

<template>
  <Button
    :label="$t('CONVERSATION_PDF.BUTTON')"
    icon="i-lucide-file-down"
    slate
    faded
    sm
    class="w-full"
    :is-loading="isExporting"
    @click="exportPdf"
  />
</template>
