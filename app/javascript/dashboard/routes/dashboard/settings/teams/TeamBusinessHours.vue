<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import {
  DEFAULT_TIMEZONE,
  HOLIDAY_DAY,
  isDayRangeValid,
  normalizeBusinessHours,
} from 'dashboard/helper/teamBusinessHours';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import Select from 'dashboard/components-next/select/Select.vue';

const { t } = useI18n();
const route = useRoute();
const store = useStore();
const teams = useMapGetter('teams/getTeams');

const team = computed(() =>
  teams.value.find(item => item.id === Number(route.params.teamId))
);

const enabled = ref(false);
const timezone = ref(DEFAULT_TIMEZONE);
const days = ref(normalizeBusinessHours());
const outOfOfficeMessage = ref('');
const isSaving = ref(false);

const dayLabels = computed(() => ({
  0: t('TEAM_BUSINESS_HOURS.DAYS.0'),
  1: t('TEAM_BUSINESS_HOURS.DAYS.1'),
  2: t('TEAM_BUSINESS_HOURS.DAYS.2'),
  3: t('TEAM_BUSINESS_HOURS.DAYS.3'),
  4: t('TEAM_BUSINESS_HOURS.DAYS.4'),
  5: t('TEAM_BUSINESS_HOURS.DAYS.5'),
  6: t('TEAM_BUSINESS_HOURS.DAYS.6'),
  [HOLIDAY_DAY]: t('TEAM_BUSINESS_HOURS.DAYS.7'),
}));

const timezoneOptions = computed(() =>
  Intl.supportedValuesOf('timeZone').map(zone => ({
    value: zone,
    label: zone,
  }))
);

const hasInvalidDay = computed(() => !days.value.every(isDayRangeValid));

const loadTeam = value => {
  if (!value) return;
  enabled.value = value.business_hours_enabled;
  timezone.value = value.business_hours_timezone || DEFAULT_TIMEZONE;
  days.value = normalizeBusinessHours(value.business_hours);
  outOfOfficeMessage.value = value.out_of_office_message || '';
};

watch(team, loadTeam, { immediate: true });

const save = async () => {
  if (hasInvalidDay.value) {
    useAlert(t('TEAM_BUSINESS_HOURS.INVALID_RANGE'));
    return;
  }
  isSaving.value = true;
  try {
    await store.dispatch('teams/update', {
      id: team.value.id,
      business_hours_enabled: enabled.value,
      business_hours_timezone: timezone.value,
      business_hours: days.value,
      out_of_office_message: outOfOfficeMessage.value,
    });
    useAlert(t('TEAM_BUSINESS_HOURS.SAVED'));
  } catch (error) {
    useAlert(t('TEAM_BUSINESS_HOURS.SAVE_ERROR'));
  } finally {
    isSaving.value = false;
  }
};

onMounted(() => {
  if (!team.value) store.dispatch('teams/get');
});
</script>

<template>
  <SettingsLayout :is-loading="!team">
    <template #header>
      <BaseSettingsHeader
        :title="$t('TEAM_BUSINESS_HOURS.HEADER', { team: team?.name })"
        :description="$t('TEAM_BUSINESS_HOURS.DESCRIPTION')"
        :back-button-label="$t('TEAM_BUSINESS_HOURS.BACK')"
        feature-name="team_management"
      >
        <template #actions>
          <span
            v-if="team?.business_hours_enabled"
            class="px-2 py-1 rounded-md text-label-small"
            :class="
              team.open_now
                ? 'bg-n-teal-9/10 text-n-teal-11'
                : 'bg-n-ruby-9/10 text-n-ruby-11'
            "
          >
            {{
              team.open_now
                ? $t('TEAM_BUSINESS_HOURS.OPEN_NOW')
                : $t('TEAM_BUSINESS_HOURS.CLOSED_NOW')
            }}
          </span>
        </template>
      </BaseSettingsHeader>
    </template>
    <template #body>
      <div class="flex flex-col gap-6 max-w-2xl">
        <label class="flex items-center gap-3 text-body-main text-n-slate-12">
          <Switch v-model="enabled" />
          {{ $t('TEAM_BUSINESS_HOURS.ENABLED') }}
        </label>

        <div
          class="flex flex-col gap-6"
          :class="{ 'opacity-50 pointer-events-none': !enabled }"
        >
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('TEAM_BUSINESS_HOURS.TIMEZONE') }}
            <Select v-model="timezone" :options="timezoneOptions" />
          </label>

          <div
            class="flex flex-col divide-y divide-n-weak border-y border-n-weak"
          >
            <div
              v-for="day in days"
              :key="day.day_of_week"
              class="flex flex-wrap items-center gap-4 py-3"
            >
              <span
                class="w-24 text-body-main text-n-slate-12"
                :class="{ 'font-medium': day.day_of_week === HOLIDAY_DAY }"
              >
                {{ dayLabels[day.day_of_week] }}
              </span>
              <label
                class="flex items-center gap-2 text-label-small text-n-slate-11"
              >
                <Switch
                  :model-value="!day.closed"
                  @update:model-value="open => (day.closed = !open)"
                />
                {{
                  day.closed
                    ? $t('TEAM_BUSINESS_HOURS.CLOSED')
                    : $t('TEAM_BUSINESS_HOURS.OPEN')
                }}
              </label>
              <template v-if="!day.closed">
                <label
                  class="flex items-center gap-2 text-label-small text-n-slate-11"
                >
                  {{ $t('TEAM_BUSINESS_HOURS.FROM') }}
                  <input v-model="day.open" type="time" class="!mb-0 w-28" />
                </label>
                <label
                  class="flex items-center gap-2 text-label-small text-n-slate-11"
                >
                  {{ $t('TEAM_BUSINESS_HOURS.TO') }}
                  <input v-model="day.close" type="time" class="!mb-0 w-28" />
                </label>
                <span
                  v-if="!isDayRangeValid(day)"
                  class="text-label-small text-n-ruby-11"
                >
                  {{ $t('TEAM_BUSINESS_HOURS.INVALID_RANGE') }}
                </span>
              </template>
              <span
                v-if="day.day_of_week === HOLIDAY_DAY"
                class="w-full text-label-small text-n-slate-11"
              >
                {{ $t('TEAM_BUSINESS_HOURS.HOLIDAY_HINT') }}
              </span>
            </div>
          </div>

          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('TEAM_BUSINESS_HOURS.OUT_OF_OFFICE') }}
            <textarea
              v-model="outOfOfficeMessage"
              rows="3"
              class="!mb-0"
              :placeholder="$t('TEAM_BUSINESS_HOURS.OUT_OF_OFFICE_PLACEHOLDER')"
            />
          </label>
        </div>

        <Button
          :label="$t('TEAM_BUSINESS_HOURS.SAVE')"
          :is-loading="isSaving"
          :disabled="enabled && hasInvalidDay"
          class="self-start"
          @click="save"
        />
      </div>
    </template>
  </SettingsLayout>
</template>
