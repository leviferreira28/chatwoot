<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import TeamHolidaysAPI from 'dashboard/api/teamHolidays';
import {
  holidayPayload,
  holidayToForm,
  holidayWhenLabel,
} from 'dashboard/helper/teamBusinessHours';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import {
  BaseTable,
  BaseTableRow,
  BaseTableCell,
} from 'dashboard/components-next/table';

const ALL_TEAMS = '';

const { t } = useI18n();
const store = useStore();
const teams = useMapGetter('teams/getTeams');

const emptyForm = () => ({
  name: '',
  teamId: ALL_TEAMS,
  allDay: true,
  date: '',
  startsAt: '',
  endsAt: '',
});

const holidays = ref([]);
const isLoading = ref(true);
const isSaving = ref(false);
const editingId = ref(null);
const form = ref(emptyForm());

const teamOptions = computed(() => [
  { value: ALL_TEAMS, label: t('TEAM_HOLIDAYS.ALL_TEAMS') },
  ...teams.value.map(team => ({ value: team.id, label: team.name })),
]);

const headers = computed(() => [
  t('TEAM_HOLIDAYS.NAME'),
  t('TEAM_HOLIDAYS.TEAM'),
  t('TEAM_HOLIDAYS.WHEN'),
  '',
]);

const isFormValid = computed(() => {
  const { name, allDay, date, startsAt, endsAt } = form.value;
  if (!name.trim()) return false;
  if (allDay) return !!date;
  return !!startsAt && !!endsAt && new Date(endsAt) > new Date(startsAt);
});

const fetchHolidays = async () => {
  const response = await TeamHolidaysAPI.get();
  holidays.value = response.data.payload;
};

const resetForm = () => {
  editingId.value = null;
  form.value = emptyForm();
};

const editHoliday = holiday => {
  editingId.value = holiday.id;
  form.value = holidayToForm(holiday);
};

const save = async () => {
  if (!isFormValid.value) {
    useAlert(t('TEAM_HOLIDAYS.INVALID'));
    return;
  }
  isSaving.value = true;
  const payload = { team_holiday: holidayPayload(form.value) };
  try {
    if (editingId.value) {
      await TeamHolidaysAPI.update(editingId.value, payload);
    } else {
      await TeamHolidaysAPI.create(payload);
    }
    useAlert(t('TEAM_HOLIDAYS.SAVED'));
    resetForm();
    await fetchHolidays();
  } catch (error) {
    useAlert(t('TEAM_HOLIDAYS.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

const deleteHoliday = async holiday => {
  try {
    await TeamHolidaysAPI.delete(holiday.id);
    useAlert(t('TEAM_HOLIDAYS.DELETED'));
    if (editingId.value === holiday.id) resetForm();
    await fetchHolidays();
  } catch (error) {
    useAlert(t('TEAM_HOLIDAYS.ERROR'));
  }
};

onMounted(async () => {
  store.dispatch('teams/get');
  try {
    await fetchHolidays();
  } finally {
    isLoading.value = false;
  }
});
</script>

<template>
  <SettingsLayout :is-loading="isLoading">
    <template #header>
      <BaseSettingsHeader
        :title="$t('TEAM_HOLIDAYS.HEADER')"
        :description="$t('TEAM_HOLIDAYS.DESCRIPTION')"
        :back-button-label="$t('TEAM_HOLIDAYS.BACK')"
        feature-name="team_management"
      />
    </template>
    <template #body>
      <div class="flex flex-col gap-8">
        <section
          class="flex flex-col gap-4 p-4 rounded-xl outline outline-1 -outline-offset-1 outline-n-weak max-w-3xl"
        >
          <h2 class="text-heading-3 text-n-slate-12">
            {{ editingId ? $t('TEAM_HOLIDAYS.EDIT') : $t('TEAM_HOLIDAYS.NEW') }}
          </h2>
          <div class="flex flex-wrap items-end gap-3">
            <label
              class="flex flex-col flex-1 min-w-48 gap-1 text-label-small text-n-slate-11"
            >
              {{ $t('TEAM_HOLIDAYS.NAME') }}
              <input
                v-model="form.name"
                type="text"
                class="!mb-0"
                :placeholder="$t('TEAM_HOLIDAYS.NAME_PLACEHOLDER')"
              />
            </label>
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('TEAM_HOLIDAYS.TEAM') }}
              <Select v-model="form.teamId" :options="teamOptions" />
            </label>
          </div>
          <div class="flex gap-2">
            <Button
              :label="$t('TEAM_HOLIDAYS.ALL_DAY')"
              :faded="!form.allDay"
              :slate="!form.allDay"
              sm
              @click="form.allDay = true"
            />
            <Button
              :label="$t('TEAM_HOLIDAYS.PERIOD')"
              :faded="form.allDay"
              :slate="form.allDay"
              sm
              @click="form.allDay = false"
            />
          </div>
          <div class="flex flex-wrap items-end gap-3">
            <label
              v-if="form.allDay"
              class="flex flex-col gap-1 text-label-small text-n-slate-11"
            >
              {{ $t('TEAM_HOLIDAYS.DATE') }}
              <input v-model="form.date" type="date" class="!mb-0" />
            </label>
            <template v-else>
              <label
                class="flex flex-col gap-1 text-label-small text-n-slate-11"
              >
                {{ $t('TEAM_HOLIDAYS.STARTS_AT') }}
                <input
                  v-model="form.startsAt"
                  type="datetime-local"
                  class="!mb-0"
                />
              </label>
              <label
                class="flex flex-col gap-1 text-label-small text-n-slate-11"
              >
                {{ $t('TEAM_HOLIDAYS.ENDS_AT') }}
                <input
                  v-model="form.endsAt"
                  type="datetime-local"
                  class="!mb-0"
                />
              </label>
            </template>
            <Button
              :label="$t('TEAM_HOLIDAYS.SAVE')"
              :is-loading="isSaving"
              :disabled="!isFormValid"
              @click="save"
            />
            <Button
              v-if="editingId"
              :label="$t('TEAM_HOLIDAYS.CANCEL')"
              slate
              faded
              @click="resetForm"
            />
          </div>
        </section>

        <BaseTable
          :headers="headers"
          :items="holidays"
          :no-data-message="$t('TEAM_HOLIDAYS.EMPTY')"
        >
          <template #row="{ items }">
            <BaseTableRow
              v-for="holiday in items"
              :key="holiday.id"
              :item="holiday"
            >
              <template #default>
                <BaseTableCell class="w-full">{{ holiday.name }}</BaseTableCell>
                <BaseTableCell class="whitespace-nowrap capitalize">
                  {{ holiday.team_name || $t('TEAM_HOLIDAYS.ALL_TEAMS') }}
                </BaseTableCell>
                <BaseTableCell class="whitespace-nowrap tabular-nums">
                  {{ holidayWhenLabel(holiday) }}
                </BaseTableCell>
                <BaseTableCell align="end" class="whitespace-nowrap">
                  <Button
                    v-tooltip.top="$t('TEAM_HOLIDAYS.EDIT')"
                    icon="i-lucide-pencil"
                    slate
                    faded
                    xs
                    @click="editHoliday(holiday)"
                  />
                  <Button
                    v-tooltip.top="$t('TEAM_HOLIDAYS.DELETE')"
                    icon="i-lucide-trash-2"
                    ruby
                    faded
                    xs
                    class="ms-2"
                    @click="deleteHoliday(holiday)"
                  />
                </BaseTableCell>
              </template>
            </BaseTableRow>
          </template>
        </BaseTable>
      </div>
    </template>
  </SettingsLayout>
</template>
