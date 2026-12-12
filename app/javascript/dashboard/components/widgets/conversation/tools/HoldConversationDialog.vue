<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import {
  HOLD_REASON_KEYS,
  HOLD_REASON_MAX_LENGTH,
} from 'dashboard/helper/conversationHold';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// "Adiar": asks the reason and puts the conversation on hold. Opened from the header's ⋮
// menu and from the right click menu of the cards.
const { t } = useI18n();
const dialogRef = ref(null);
const conversationId = ref(null);
const reasonKey = ref(null);
const otherReason = ref('');
const isSaving = ref(false);

const reason = computed(() =>
  reasonKey.value === 'OTHER'
    ? otherReason.value.trim()
    : reasonKey.value && t(`CONVERSATION_HOLD.REASONS.${reasonKey.value}`)
);

const open = conversation => {
  conversationId.value = conversation.id;
  reasonKey.value = null;
  otherReason.value = '';
  dialogRef.value.open();
};

const putOnHold = async () => {
  if (!reason.value) return;
  isSaving.value = true;
  try {
    await ConversationToolsAPI.hold(conversationId.value, reason.value);
    useAlert(t('CONVERSATION_HOLD.STARTED'));
    dialogRef.value.close();
  } catch (error) {
    useAlert(error?.response?.data?.error || t('CONVERSATION_HOLD.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

defineExpose({ open });
</script>

<template>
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
</template>
