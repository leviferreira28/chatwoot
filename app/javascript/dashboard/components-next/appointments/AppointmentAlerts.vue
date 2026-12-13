<script setup>
import { onMounted, onUnmounted, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import { messageStamp } from 'shared/helpers/timeHelper';
import { useAppointments } from 'dashboard/composables/useAppointments';
import Button from 'dashboard/components-next/button/Button.vue';

// The warnings of "Agendamentos": when an appointment's time comes (or the agent opens the
// dashboard with late ones), a card in the corner with a sound and the shortcuts to start
// the conversation, be reminded again in 15 minutes or mark it done
const ALERT_SOUND = '/audio/dashboard/bell.mp3';

const { t } = useI18n();
const router = useRouter();
const currentUserId = useMapGetter('getCurrentUserID');
const currentUser = useMapGetter('getCurrentUser');
const { alerts, loadMine, warn, dismiss, finish, remindAgain } =
  useAppointments();

const playSound = () => {
  const volume = currentUser.value?.ui_settings?.notification_volume ?? 100;
  const audio = new Audio(ALERT_SOUND);
  audio.volume = volume / 100;
  audio.play().catch(() => {});
};

const onDue = appointment => {
  if (appointment.user_id !== currentUserId.value) return;
  warn(appointment);
  playSound();
};

const startConversation = appointment => {
  if (appointment.conversation_id) {
    router.push({
      name: 'inbox_conversation',
      params: { conversation_id: appointment.conversation_id },
    });
  } else {
    emitter.emit(BUS_EVENTS.QUICK_START_CONVERSATION, {
      phone: appointment.contact.phone_number,
      name: appointment.contact.name,
    });
  }
  dismiss(appointment.id);
};

const run = async (action, appointment) => {
  try {
    await action(appointment.id);
  } catch (error) {
    useAlert(t('APPOINTMENTS.ERROR'));
  }
};

watch(
  currentUserId,
  userId => {
    if (userId) loadMine(userId).catch(() => {});
  },
  { immediate: true }
);
onMounted(() => emitter.on(BUS_EVENTS.APPOINTMENT_DUE, onDue));
onUnmounted(() => emitter.off(BUS_EVENTS.APPOINTMENT_DUE, onDue));
</script>

<template>
  <div
    v-if="alerts.length"
    class="fixed z-50 flex flex-col gap-2 end-4 bottom-4 w-80 max-w-[calc(100vw-2rem)]"
  >
    <div
      v-for="appointment in alerts.slice(0, 3)"
      :key="appointment.id"
      class="flex flex-col gap-2 p-3 rounded-xl shadow-lg bg-n-solid-2 outline outline-1 -outline-offset-1 outline-n-amber-6"
    >
      <div class="flex items-start gap-2">
        <span
          class="i-lucide-calendar-clock size-4 flex-shrink-0 mt-0.5 text-n-amber-11"
        />
        <div class="flex flex-col min-w-0 flex-1">
          <span class="text-label-small font-medium text-n-amber-11">
            {{
              $t('APPOINTMENTS.ALERT_TITLE', {
                time: messageStamp(appointment.due_at, 'dd/MM HH:mm'),
              })
            }}
          </span>
          <span class="text-body-main text-n-slate-12 truncate">
            {{ appointment.contact.name }}
          </span>
          <p class="mb-0 text-label-small text-n-slate-11 line-clamp-3">
            {{ appointment.description }}
          </p>
        </div>
        <button
          type="button"
          class="grid flex-shrink-0 place-content-center size-5 rounded text-n-slate-11 hover:bg-n-alpha-2"
          :aria-label="$t('APPOINTMENTS.CLOSE')"
          @click="dismiss(appointment.id)"
        >
          <span class="i-lucide-x size-3.5" />
        </button>
      </div>
      <div class="flex flex-wrap gap-1.5">
        <Button
          :label="
            appointment.conversation_id
              ? $t('APPOINTMENTS.OPEN_CONVERSATION')
              : $t('APPOINTMENTS.START_CONVERSATION')
          "
          size="xs"
          @click="startConversation(appointment)"
        />
        <Button
          :label="$t('APPOINTMENTS.REMIND_AGAIN')"
          size="xs"
          slate
          faded
          @click="run(remindAgain, appointment)"
        />
        <Button
          :label="$t('APPOINTMENTS.DONE')"
          size="xs"
          teal
          faded
          @click="run(finish, appointment)"
        />
      </div>
    </div>
    <span
      v-if="alerts.length > 3"
      class="self-end text-label-small text-n-slate-11"
    >
      {{ $t('APPOINTMENTS.MORE_ALERTS', { count: alerts.length - 3 }) }}
    </span>
  </div>
</template>
