<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import TeamHolidaysAPI from 'dashboard/api/teamHolidays';
import {
  BRAZIL_STATES,
  HOLIDAY_SCOPES,
  holidayPayload,
  holidayPlace,
  holidayToForm,
  holidayWhenLabel,
  HOLIDAY_HOURS_MODES,
  isHolidayHoursValid,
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

const DEFAULT_STATE = 'BA';

const emptyForm = () => ({
  name: '',
  scope: 'national',
  state: DEFAULT_STATE,
  city: '',
  teamId: ALL_TEAMS,
  allDay: true,
  date: '',
  startsAt: '',
  endsAt: '',
  hoursMode: 'team',
  openTime: '08:00',
  closeTime: '12:00',
});

const holidays = ref([]);
const isLoading = ref(true);
const isSaving = ref(false);
const editingId = ref(null);
const form = ref(emptyForm());
const autoNational = ref(false);
const isTogglingNational = ref(false);
const cities = ref([]);

const stateOptions = BRAZIL_STATES.map(state => ({
  value: state,
  label: state,
}));
const cityOptions = computed(() =>
  cities.value.map(city => ({ value: city, label: city }))
);

// Cities of the chosen state for a municipal holiday; without the IBGE list the city is typed
watch(
  () => [form.value.scope, form.value.state],
  async ([scope, state]) => {
    cities.value = [];
    if (scope !== 'municipal' || !state) return;
    try {
      const response = await TeamHolidaysAPI.cities(state);
      cities.value = response.data.payload;
    } catch (error) {
      cities.value = [];
    }
  }
);

const teamOptions = computed(() => [
  { value: ALL_TEAMS, label: t('TEAM_HOLIDAYS.ALL_TEAMS') },
  ...teams.value.map(team => ({ value: team.id, label: team.name })),
]);

const headers = computed(() => [
  t('TEAM_HOLIDAYS.NAME'),
  t('TEAM_HOLIDAYS.SCOPE'),
  t('TEAM_HOLIDAYS.TEAM'),
  t('TEAM_HOLIDAYS.WHEN'),
  '',
]);

// What the holiday does to the hours, for the list
const hoursLabel = holiday =>
  holiday.hours_mode === 'custom'
    ? t('TEAM_HOLIDAYS.HOURS_CUSTOM', {
        open: holiday.open_time,
        close: holiday.close_time,
      })
    : t(`TEAM_HOLIDAYS.HOURS_MODES.${holiday.hours_mode || 'team'}`);

const isFormValid = computed(() => {
  const { name, scope, state, city, allDay, date, startsAt, endsAt } =
    form.value;
  if (!name.trim()) return false;
  if (scope !== 'national' && !state) return false;
  if (scope === 'municipal' && !city.trim()) return false;
  if (allDay) return !!date && isHolidayHoursValid(form.value);
  return !!startsAt && !!endsAt && new Date(endsAt) > new Date(startsAt);
});

const fetchHolidays = async () => {
  const response = await TeamHolidaysAPI.get();
  holidays.value = response.data.payload;
  autoNational.value = response.data.auto_national;
};

const toggleNational = async () => {
  isTogglingNational.value = true;
  try {
    const response = await TeamHolidaysAPI.setNational(!autoNational.value);
    holidays.value = response.data.payload;
    autoNational.value = response.data.auto_national;
    useAlert(
      autoNational.value
        ? t('TEAM_HOLIDAYS.NATIONAL_ON')
        : t('TEAM_HOLIDAYS.NATIONAL_OFF')
    );
  } catch (error) {
    useAlert(t('TEAM_HOLIDAYS.ERROR'));
  } finally {
    isTogglingNational.value = false;
  }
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
        <label
          class="flex items-start gap-3 p-4 rounded-xl outline outline-1 -outline-offset-1 outline-n-weak max-w-3xl cursor-pointer"
        >
          <input
            type="checkbox"
            class="mt-1"
            :checked="autoNational"
            :disabled="isTogglingNational"
            @change="toggleNational"
          />
          <span class="flex flex-col gap-1">
            <span class="text-body-main font-medium text-n-slate-12">
              {{ $t('TEAM_HOLIDAYS.NATIONAL_AUTO') }}
            </span>
            <span class="text-label-small text-n-slate-11">
              {{ $t('TEAM_HOLIDAYS.NATIONAL_AUTO_HINT') }}
            </span>
          </span>
        </label>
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
          <div class="flex flex-wrap items-end gap-3">
            <div class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('TEAM_HOLIDAYS.SCOPE') }}
              <div class="flex gap-2">
                <Button
                  v-for="scope in HOLIDAY_SCOPES"
                  :key="scope"
                  :label="$t(`TEAM_HOLIDAYS.SCOPES.${scope}`)"
                  :faded="form.scope !== scope"
                  :slate="form.scope !== scope"
                  sm
                  @click="form.scope = scope"
                />
              </div>
            </div>
            <label
              v-if="form.scope !== 'national'"
              class="flex flex-col gap-1 text-label-small text-n-slate-11"
            >
              {{ $t('TEAM_HOLIDAYS.STATE') }}
              <Select v-model="form.state" :options="stateOptions" />
            </label>
            <label
              v-if="form.scope === 'municipal'"
              class="flex flex-col flex-1 min-w-48 gap-1 text-label-small text-n-slate-11"
            >
              {{ $t('TEAM_HOLIDAYS.CITY') }}
              <Select
                v-if="cityOptions.length"
                v-model="form.city"
                :options="cityOptions"
              />
              <input
                v-else
                v-model="form.city"
                type="text"
                class="!mb-0"
                :placeholder="$t('TEAM_HOLIDAYS.CITY_PLACEHOLDER')"
              />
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
            <template v-if="form.allDay">
              <label
                class="flex flex-col gap-1 text-label-small text-n-slate-11"
              >
                {{ $t('TEAM_HOLIDAYS.HOURS') }}
                <select v-model="form.hoursMode" class="!mb-0">
                  <option
                    v-for="mode in HOLIDAY_HOURS_MODES"
                    :key="mode"
                    :value="mode"
                  >
                    {{ $t(`TEAM_HOLIDAYS.HOURS_MODES.${mode}`) }}
                  </option>
                </select>
              </label>
              <template v-if="form.hoursMode === 'custom'">
                <label
                  class="flex flex-col gap-1 text-label-small text-n-slate-11"
                >
                  {{ $t('TEAM_BUSINESS_HOURS.FROM') }}
                  <input
                    v-model="form.openTime"
                    type="time"
                    class="!mb-0 w-28"
                  />
                </label>
                <label
                  class="flex flex-col gap-1 text-label-small text-n-slate-11"
                >
                  {{ $t('TEAM_BUSINESS_HOURS.TO') }}
                  <input
                    v-model="form.closeTime"
                    type="time"
                    class="!mb-0 w-28"
                  />
                </label>
              </template>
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
                <BaseTableCell class="w-full">
                  <span class="flex items-center gap-2">
                    {{ holiday.name }}
                    <span
                      v-if="holiday.automatic"
                      class="px-1.5 rounded bg-n-alpha-2 text-xxs text-n-slate-11"
                    >
                      {{ $t('TEAM_HOLIDAYS.AUTOMATIC') }}
                    </span>
                  </span>
                </BaseTableCell>
                <BaseTableCell class="whitespace-nowrap">
                  {{ $t(`TEAM_HOLIDAYS.SCOPES.${holiday.holiday_scope}`) }}
                  <span v-if="holidayPlace(holiday)" class="text-n-slate-11">
                    {{
                      $t('TEAM_HOLIDAYS.PLACE', {
                        place: holidayPlace(holiday),
                      })
                    }}
                  </span>
                </BaseTableCell>
                <BaseTableCell class="whitespace-nowrap capitalize">
                  {{ holiday.team_name || $t('TEAM_HOLIDAYS.ALL_TEAMS') }}
                </BaseTableCell>
                <BaseTableCell class="whitespace-nowrap tabular-nums">
                  {{ holidayWhenLabel(holiday) }}
                  <span
                    v-if="holiday.all_day"
                    class="block text-label-small text-n-slate-11"
                  >
                    {{ hoursLabel(holiday) }}
                  </span>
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
