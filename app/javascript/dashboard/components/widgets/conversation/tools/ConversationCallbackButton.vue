<script setup>
import { computed, onMounted, onUnmounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { emitter } from 'shared/helpers/mitt';
import { useAlert } from 'dashboard/composables';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import {
  conversationCallback,
  isCallbackLate,
} from 'dashboard/helper/conversationCallback';
import { useNow } from '@vueuse/core';
import { messageStamp } from 'shared/helpers/timeHelper';
import { useAppointments } from 'dashboard/composables/useAppointments';
import AppointmentDialog from 'dashboard/components-next/appointments/AppointmentDialog.vue';
import { CONVERSATION_TOOL_EVENT, CONVERSATION_TOOLS } from './events';

// Pending return: "Agendar retorno" in the ⋮ menu schedules an appointment for the
// conversation (Agendamentos). While it is pending, the header shows what to return about
// and when; a click marks it done.
const props = defineProps({
  conversation: { type: Object, required: true },
});

const { t } = useI18n();
const { track, dismiss } = useAppointments();
const dialogRef = ref(null);
const isSaving = ref(false);

const callback = computed(() => conversationCallback(props.conversation));
// Yellow until the scheduled time, red once it is late
const now = useNow({ interval: 30000 });
const isLate = computed(() =>
  isCallbackLate(callback.value, now.value.getTime())
);
const dueLabel = computed(() =>
  callback.value?.due_at
    ? messageStamp(callback.value.due_at, 'dd/MM HH:mm')
    : ''
);

const onTool = ({ tool }) => {
  if (tool !== CONVERSATION_TOOLS.CALLBACK) return;
  dialogRef.value.open({ conversation: props.conversation });
};
onMounted(() => emitter.on(CONVERSATION_TOOL_EVENT, onTool));
onUnmounted(() => emitter.off(CONVERSATION_TOOL_EVENT, onTool));

const done = async () => {
  const appointmentId = callback.value?.appointment_id;
  isSaving.value = true;
  try {
    await ConversationToolsAPI.clearCallback(props.conversation.id);
    // The top bar's count and the warning card drop it right away, not only after F5
    if (appointmentId) {
      track({ id: appointmentId, status: 'done' });
      dismiss(appointmentId);
    }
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
      class="flex items-center gap-1.5 h-8 px-3 rounded-lg text-xs font-medium max-w-60"
      :class="
        isLate ? 'bg-n-ruby-3 text-n-ruby-11' : 'bg-n-amber-3 text-n-amber-11'
      "
      :disabled="isSaving"
      @click="done"
    >
      <span class="i-lucide-calendar-clock size-4 flex-shrink-0" />
      <span v-if="dueLabel" class="flex-shrink-0">{{ dueLabel }}</span>
      <span class="truncate">{{ callback.note }}</span>
      <span class="i-lucide-check size-3.5 flex-shrink-0" />
    </button>
    <AppointmentDialog ref="dialogRef" @saved="track" />
  </div>
</template>
