import { computed, ref } from 'vue';
import AppointmentsAPI from 'dashboard/api/appointments';
import { appointmentGroup } from 'dashboard/helper/appointments';

// "Agendamentos" of the signed-in agent, shared by the top bar shortcut and the warning
// cards: the pending ones (today's count) and those whose time has come
const pending = ref([]);
const alerts = ref([]);

const upsert = (list, appointment) => [
  ...list.filter(item => item.id !== appointment.id),
  appointment,
];

export function useAppointments() {
  // Own pending appointments; the late ones become warnings, as when the agent was away
  const loadMine = async userId => {
    const { data } = await AppointmentsAPI.list({
      status: 'pending',
      user_id: userId,
    });
    pending.value = data.filter(item => item.user_id === userId);
    pending.value
      .filter(item => appointmentGroup(item) === 'LATE')
      .forEach(item => {
        alerts.value = upsert(alerts.value, item);
      });
  };

  const warn = appointment => {
    alerts.value = upsert(alerts.value, appointment);
    pending.value = upsert(pending.value, appointment);
  };

  const dismiss = appointmentId => {
    alerts.value = alerts.value.filter(item => item.id !== appointmentId);
  };

  const finish = async appointmentId => {
    await AppointmentsAPI.done(appointmentId);
    dismiss(appointmentId);
    pending.value = pending.value.filter(item => item.id !== appointmentId);
  };

  const remindAgain = async appointmentId => {
    const { data } = await AppointmentsAPI.remindAgain(appointmentId);
    dismiss(appointmentId);
    pending.value = upsert(pending.value, data);
  };

  // Keeps the shortcut's count right after the page creates or edits one
  const track = appointment => {
    if (appointment.status === 'done') {
      pending.value = pending.value.filter(item => item.id !== appointment.id);
    } else {
      pending.value = upsert(pending.value, appointment);
    }
  };

  const todayCount = computed(
    () =>
      pending.value.filter(item =>
        ['LATE', 'TODAY'].includes(appointmentGroup(item))
      ).length
  );

  return {
    alerts: computed(() => alerts.value),
    todayCount,
    loadMine,
    warn,
    dismiss,
    finish,
    remindAgain,
    track,
  };
}
