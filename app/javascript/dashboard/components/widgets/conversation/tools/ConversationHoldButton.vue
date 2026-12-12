<script setup>
import { computed, onMounted, onUnmounted, ref } from 'vue';
import { emitter } from 'shared/helpers/mitt';
import { CONVERSATION_TOOL_EVENT, CONVERSATION_TOOLS } from './events';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import {
  HOLD_REASON_KEYS,
  HOLD_REASON_MAX_LENGTH,
  conversationHold,
} from 'dashboard/helper/conversationHold';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// Puts the conversation on hold while the agent waits on something outside the chat:
// it stops counting toward the agent's limit until the customer writes again. It starts
// from the header's ⋮ menu; while on hold, the header shows the reason to resume it.
const props = defineProps({
  conversation: { type: Object, required: true },
});

const { t } = useI18n();
const dialogRef = ref(null);
const reasonKey = ref(null);
const otherReason = ref('');
const isSaving = ref(false);

const hold = computed(() => conversationHold(props.conversation));
const canHold = computed(
  () =>
    props.conversation.status === 'open' && !!props.conversation.meta?.assignee
);
const reason = computed(() =>
  reasonKey.value === 'OTHER'
    ? otherReason.value.trim()
    : reasonKey.value && t(`CONVERSATION_HOLD.REASONS.${reasonKey.value}`)
);

const openDialog = () => {
  reasonKey.value = null;
  otherReason.value = '';
  dialogRef.value.open();
};

const onTool = ({ tool }) => {
  if (tool === CONVERSATION_TOOLS.HOLD && canHold.value) openDialog();
};
onMounted(() => emitter.on(CONVERSATION_TOOL_EVENT, onTool));
onUnmounted(() => emitter.off(CONVERSATION_TOOL_EVENT, onTool));

const putOnHold = async () => {
  if (!reason.value) return;
  isSaving.value = true;
  try {
    await ConversationToolsAPI.hold(props.conversation.id, reason.value);
    useAlert(t('CONVERSATION_HOLD.STARTED'));
    dialogRef.value.close();
  } catch (error) {
    useAlert(error?.response?.data?.error || t('CONVERSATION_HOLD.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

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

    <Dialog
      ref="dialogRef"
      :title="$t('CONVERSATION_HOLD.TITLE')"
      :description="$t('CONVERSATION_HOLD.DESCRIPTION')"
      :confirm-button-label="$t('CONVERSATION_HOLD.CONFIRM')"
      :disable-confirm-button="!reason"
      :is-loading="isSaving"
      width="md"
      @confirm="putOnHold"
    >
      <div class="flex flex-col gap-2">
        <button
          v-for="key in [...HOLD_REASON_KEYS, 'OTHER']"
          :key="key"
          type="button"
          class="flex items-center gap-2 px-3 py-2 rounded-lg text-start text-body-main outline outline-1 -outline-offset-1"
          :class="
            reasonKey === key
              ? 'bg-n-blue-2 text-n-blue-11 outline-n-blue-7'
              : 'text-n-slate-12 outline-n-weak hover:outline-n-strong'
          "
          @click="reasonKey = key"
        >
          <span
            class="size-4"
            :class="
              reasonKey === key ? 'i-lucide-circle-check' : 'i-lucide-circle'
            "
          />
          {{ $t(`CONVERSATION_HOLD.REASONS.${key}`) }}
        </button>
        <input
          v-if="reasonKey === 'OTHER'"
          v-model="otherReason"
          type="text"
          class="!mb-0"
          :maxlength="HOLD_REASON_MAX_LENGTH"
          :placeholder="$t('CONVERSATION_HOLD.OTHER_PLACEHOLDER')"
        />
      </div>
    </Dialog>
  </div>
</template>
