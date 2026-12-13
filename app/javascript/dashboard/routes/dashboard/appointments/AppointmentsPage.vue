<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import { useAdmin } from 'dashboard/composables/useAdmin';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import { messageStamp } from 'shared/helpers/timeHelper';
import AppointmentsAPI from 'dashboard/api/appointments';
import {
  APPOINTMENT_GROUPS,
  appointmentGroup,
} from 'dashboard/helper/appointments';
import { useAppointments } from 'dashboard/composables/useAppointments';
import SettingsLayout from 'dashboard/routes/dashboard/settings/SettingsLayout.vue';
import BaseSettingsHeader from 'dashboard/routes/dashboard/settings/components/BaseSettingsHeader.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import AppointmentDialog from 'dashboard/components-next/appointments/AppointmentDialog.vue';

// "Agendamentos": returns and future services, in late, today, next and done. Each agent
// sees their own; administrators see everyone's and can pick an agent.
const { t } = useI18n();
const router = useRouter();
const { isAdmin } = useAdmin();
const agents = useMapGetter('agents/getAgents');
const { track } = useAppointments();

const appointments = ref([]);
const isLoading = ref(true);
const activeGroup = ref('TODAY');
const agentId = ref('');
const dialogRef = ref(null);

const fetchAppointments = async () => {
  isLoading.value = true;
  try {
    const params = {
      status: activeGroup.value === 'DONE' ? 'done' : 'pending',
    };
    if (agentId.value) params.user_id = agentId.value;
    const { data } = await AppointmentsAPI.list(params);
    appointments.value = data;
  } catch (error) {
    useAlert(t('APPOINTMENTS.ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const counts = computed(() =>
  Object.fromEntries(
    APPOINTMENT_GROUPS.map(group => [
      group,
      appointments.value.filter(item => appointmentGroup(item) === group)
        .length,
    ])
  )
);

const rows = computed(() => {
  const list = appointments.value.filter(
    item => appointmentGroup(item) === activeGroup.value
  );
  return activeGroup.value === 'DONE' ? [...list].reverse() : list;
});

const onSaved = saved => {
  track(saved);
  fetchAppointments();
};

const finish = async appointment => {
  try {
    const { data } = await AppointmentsAPI.done(appointment.id);
    track(data);
    await fetchAppointments();
  } catch (error) {
    useAlert(t('APPOINTMENTS.ERROR'));
  }
};
const remove = async appointment => {
  try {
    await AppointmentsAPI.delete(appointment.id);
    track({ ...appointment, status: 'done' });
    await fetchAppointments();
  } catch (error) {
    useAlert(t('APPOINTMENTS.ERROR'));
  }
};

const startConversation = appointment => {
  if (appointment.conversation_id) {
    router.push({
      name: 'inbox_conversation',
      params: { conversation_id: appointment.conversation_id },
    });
    return;
  }
  emitter.emit(BUS_EVENTS.QUICK_START_CONVERSATION, {
    phone: appointment.contact.phone_number,
    name: appointment.contact.name,
  });
};

watch(activeGroup, (group, previous) => {
  if ((group === 'DONE') !== (previous === 'DONE')) fetchAppointments();
});
watch(agentId, fetchAppointments);
onMounted(fetchAppointments);
</script>

<template>
  <div class="w-full h-full overflow-y-auto">
    <SettingsLayout
      :is-loading="isLoading"
      :no-records-found="!rows.length"
      :no-records-message="$t('APPOINTMENTS.EMPTY')"
    >
      <template #header>
        <BaseSettingsHeader
          :title="$t('APPOINTMENTS.TITLE')"
          :description="$t('APPOINTMENTS.PAGE_DESCRIPTION')"
        >
          <template #actions>
            <Button
              :label="$t('APPOINTMENTS.NEW')"
              icon="i-lucide-calendar-plus"
              size="sm"
              @click="dialogRef.open()"
            />
          </template>
        </BaseSettingsHeader>
      </template>
      <template #preBody>
        <div class="flex flex-wrap items-center gap-2 mb-4">
          <div class="flex gap-1 p-0.5 rounded-lg bg-n-alpha-2">
            <button
              v-for="group in APPOINTMENT_GROUPS"
              :key="group"
              type="button"
              class="px-3 py-1 rounded-md text-label-small"
              :class="
                activeGroup === group
                  ? 'bg-n-solid-1 text-n-slate-12 shadow-sm'
                  : 'text-n-slate-11'
              "
              @click="activeGroup = group"
            >
              {{ $t(`APPOINTMENTS.GROUPS.${group}`) }}
              <span v-if="group !== 'DONE' && counts[group]">
                ({{ counts[group] }})
              </span>
            </button>
          </div>
          <select v-if="isAdmin" v-model="agentId" class="!mb-0 !w-auto">
            <option value="">{{ $t('APPOINTMENTS.ALL_AGENTS') }}</option>
            <option v-for="agent in agents" :key="agent.id" :value="agent.id">
              {{ agent.available_name || agent.name }}
            </option>
          </select>
        </div>
      </template>
      <template #body>
        <ul class="flex flex-col gap-2 m-0 p-0 list-none">
          <li
            v-for="appointment in rows"
            :key="appointment.id"
            class="flex flex-wrap items-center gap-3 px-4 py-3 rounded-xl outline outline-1 -outline-offset-1 bg-n-solid-2"
            :class="
              activeGroup === 'LATE' ? 'outline-n-ruby-6' : 'outline-n-weak'
            "
          >
            <div class="flex flex-col min-w-[5rem]">
              <span class="text-body-main font-medium text-n-slate-12">
                {{ messageStamp(appointment.due_at, 'HH:mm') }}
              </span>
              <span class="text-label-small text-n-slate-11">
                {{ messageStamp(appointment.due_at, 'dd/MM/yyyy') }}
              </span>
            </div>
            <div class="flex flex-col flex-1 min-w-[12rem]">
              <span class="text-body-main text-n-slate-12 truncate">
                {{ appointment.contact.name }}
                <span class="text-n-slate-11">
                  {{ appointment.contact.phone_number }}
                </span>
              </span>
              <span class="text-label-small text-n-slate-11 line-clamp-2">
                {{ appointment.description }}
              </span>
              <span v-if="isAdmin" class="text-label-small text-n-slate-10">
                {{ appointment.user_name }}
              </span>
            </div>
            <div class="flex items-center gap-1.5">
              <Button
                :label="
                  appointment.conversation_id
                    ? $t('APPOINTMENTS.OPEN_CONVERSATION')
                    : $t('APPOINTMENTS.START_CONVERSATION')
                "
                size="xs"
                faded
                @click="startConversation(appointment)"
              />
              <template v-if="appointment.status !== 'done'">
                <Button
                  v-tooltip.top="$t('APPOINTMENTS.DONE')"
                  icon="i-lucide-check"
                  teal
                  xs
                  ghost
                  @click="finish(appointment)"
                />
                <Button
                  v-tooltip.top="$t('APPOINTMENTS.EDIT')"
                  icon="i-woot-edit-pen"
                  slate
                  xs
                  ghost
                  @click="dialogRef.open({ appointment })"
                />
              </template>
              <Button
                v-tooltip.top="$t('APPOINTMENTS.DELETE')"
                icon="i-lucide-trash-2"
                ruby
                xs
                ghost
                @click="remove(appointment)"
              />
            </div>
          </li>
        </ul>
      </template>
    </SettingsLayout>
    <AppointmentDialog ref="dialogRef" @saved="onSaved" />
  </div>
</template>
