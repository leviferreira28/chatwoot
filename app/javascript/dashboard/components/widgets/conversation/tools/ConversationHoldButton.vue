<script setup>
import { computed, onMounted, onUnmounted, ref } from 'vue';
import { emitter } from 'shared/helpers/mitt';
import { CONVERSATION_TOOL_EVENT, CONVERSATION_TOOLS } from './events';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import { conversationHold } from 'dashboard/helper/conversationHold';
import HoldConversationDialog from './HoldConversationDialog.vue';

// Puts the conversation on hold while the agent waits on something outside the chat:
// it stops counting toward the agent's limit until the customer writes again. It starts
// from the header's ⋮ menu; while on hold, the header shows the reason to resume it.
const props = defineProps({
  conversation: { type: Object, required: true },
});

const { t } = useI18n();
const dialogRef = ref(null);
const isSaving = ref(false);

const hold = computed(() => conversationHold(props.conversation));
const canHold = computed(
  () =>
    props.conversation.status === 'open' && !!props.conversation.meta?.assignee
);

const onTool = ({ tool }) => {
  if (tool === CONVERSATION_TOOLS.HOLD && canHold.value) {
    dialogRef.value.open(props.conversation);
  }
};
onMounted(() => emitter.on(CONVERSATION_TOOL_EVENT, onTool));
onUnmounted(() => emitter.off(CONVERSATION_TOOL_EVENT, onTool));

const resume = async () => {
  isSaving.value = true;
  try {
    await ConversationToolsAPI.releaseHold(props.conversation.id);
    useAlert(t('CONVERSATION_HOLD.RESUMED'));
  } catch (error) {
    useAlert(t('CONVERSATION_HOLD.ERROR'));
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <div v-if="hold || canHold" class="flex items-center">
    <button
      v-if="hold"
      v-tooltip.top="$t('CONVERSATION_HOLD.RESUME_HINT')"
      type="button"
      class="flex items-center gap-1.5 h-8 px-3 rounded-lg bg-n-amber-3 text-n-amber-11 text-xs font-medium max-w-52"
      :disabled="isSaving"
      @click="resume"
    >
      <span class="i-lucide-circle-pause size-4 flex-shrink-0" />
      <span class="truncate">{{ hold.reason }}</span>
      <span class="i-lucide-play size-3.5 flex-shrink-0" />
    </button>
    <HoldConversationDialog ref="dialogRef" />
  </div>
</template>
