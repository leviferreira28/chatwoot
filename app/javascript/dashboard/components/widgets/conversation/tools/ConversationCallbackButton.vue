<script setup>
import { computed, onMounted, onUnmounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { emitter } from 'shared/helpers/mitt';
import { useAlert } from 'dashboard/composables';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import {
  CALLBACK_NOTE_MAX_LENGTH,
  conversationCallback,
} from 'dashboard/helper/conversationCallback';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import { CONVERSATION_TOOL_EVENT, CONVERSATION_TOOLS } from './events';

// Retorno pendente: flags that the customer is owed a return, from the header's ⋮ menu.
// While flagged, the header shows what to return about; a click marks it done.
const props = defineProps({
  conversation: { type: Object, required: true },
});

const { t } = useI18n();
const dialogRef = ref(null);
const note = ref('');
const isSaving = ref(false);

const callback = computed(() => conversationCallback(props.conversation));

const onTool = ({ tool }) => {
  if (tool !== CONVERSATION_TOOLS.CALLBACK) return;
  note.value = '';
  dialogRef.value.open();
};
onMounted(() => emitter.on(CONVERSATION_TOOL_EVENT, onTool));
onUnmounted(() => emitter.off(CONVERSATION_TOOL_EVENT, onTool));

const flag = async () => {
  if (!note.value.trim()) return;
  isSaving.value = true;
  try {
    await ConversationToolsAPI.flagCallback(
      props.conversation.id,
      note.value.trim()
    );
    useAlert(t('CONVERSATION_CALLBACK.FLAGGED'));
    dialogRef.value.close();
  } catch (error) {
    useAlert(error?.response?.data?.error || t('CONVERSATION_CALLBACK.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

const done = async () => {
  isSaving.value = true;
  try {
    await ConversationToolsAPI.clearCallback(props.conversation.id);
    useAlert(t('CONVERSATION_CALLBACK.DONE'));
  } catch (error) {
    useAlert(t('CONVERSATION_CALLBACK.ERROR'));
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <div class="flex items-center">
    <button
      v-if="callback"
      v-tooltip.top="
        $t('CONVERSATION_CALLBACK.DONE_HINT', { name: callback.by_name })
      "
      type="button"
      class="flex items-center gap-1.5 h-8 px-3 rounded-lg bg-n-ruby-3 text-n-ruby-11 text-xs font-medium max-w-52"
      :disabled="isSaving"
      @click="done"
    >
      <span class="i-lucide-bell-ring size-4 flex-shrink-0" />
      <span class="truncate">{{ callback.note }}</span>
      <span class="i-lucide-check size-3.5 flex-shrink-0" />
    </button>
    <Dialog
      ref="dialogRef"
      :title="$t('CONVERSATION_CALLBACK.TITLE')"
      :description="$t('CONVERSATION_CALLBACK.DESCRIPTION')"
      :confirm-button-label="$t('CONVERSATION_CALLBACK.CONFIRM')"
      :disable-confirm-button="!note.trim()"
      :is-loading="isSaving"
      width="md"
      @confirm="flag"
    >
      <textarea
        v-model="note"
        rows="3"
        class="!mb-0"
        :maxlength="CALLBACK_NOTE_MAX_LENGTH"
        :placeholder="$t('CONVERSATION_CALLBACK.PLACEHOLDER')"
      />
    </Dialog>
  </div>
</template>
