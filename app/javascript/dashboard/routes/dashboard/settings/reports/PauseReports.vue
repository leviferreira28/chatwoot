<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useIntervalFn } from '@vueuse/core';
import format from 'date-fns/format';
import fromUnixTime from 'date-fns/fromUnixTime';
import subDays from 'date-fns/subDays';
import differenceInCalendarDays from 'date-fns/differenceInCalendarDays';
import { useAlert } from 'dashboard/composables';
import AgentPausesAPI from 'dashboard/api/agentPauses';
import PauseReasonsAPI from 'dashboard/api/pauseReasons';
import AgentsAPI from 'dashboard/api/agents';
import { downloadCsvFile } from 'dashboard/helper/downloadHelper';
import {
  MAX_REPORT_RANGE_DAYS,
  PAUSE_STATUS_POLL_INTERVAL_MS,
  PAUSE_CLOCK_TICK_MS,
  elapsedPauseSeconds,
  isPauseOverLimit,
  summarizePausesByAgent,
} from 'dashboard/helper/agentPause';
import { formatDuration, rowsToCsv } from 'dashboard/helper/reportExport';
import ReportHeader from './components/ReportHeader.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import {
  BaseTable,
  BaseTableRow,
  BaseTableCell,
} from 'dashboard/components-next/table';

const DATE_INPUT_FORMAT = 'yyyy-MM-dd';
const DATE_TIME_FORMAT = 'dd/MM/yyyy HH:mm';
const DEFAULT_RANGE_DAYS = 7;
const ALL_OPTION = '';

const { t } = useI18n();

const activePauses = ref([]);
const pauses = ref([]);
const agents = ref([]);
const reasons = ref([]);
const isLoading = ref(false);
const now = ref(Date.now());
const fromDate = ref(
  format(subDays(new Date(), DEFAULT_RANGE_DAYS - 1), DATE_INPUT_FORMAT)
);
const toDate = ref(format(new Date(), DATE_INPUT_FORMAT));
const selectedUserId = ref(ALL_OPTION);
const selectedReasonId = ref(ALL_OPTION);

const formatTime = timestamp =>
  timestamp ? format(fromUnixTime(timestamp), DATE_TIME_FORMAT) : '';

const durationLabel = pause =>
  formatDuration(elapsedPauseSeconds(pause, now.value));

const agentOptions = computed(() => [
  { value: ALL_OPTION, label: t('AGENT_PAUSE.REPORT.ALL_AGENTS') },
  ...agents.value.map(agent => ({ value: agent.id, label: agent.name })),
]);

const reasonOptions = computed(() => [
  { value: ALL_OPTION, label: t('AGENT_PAUSE.REPORT.ALL_REASONS') },
  ...reasons.value.map(reason => ({ value: reason.id, label: reason.name })),
]);

const summary = computed(() => summarizePausesByAgent(pauses.value, now.value));

const activeHeaders = computed(() => [
  t('AGENT_PAUSE.REPORT.AGENT'),
  t('AGENT_PAUSE.REPORT.REASON'),
  t('AGENT_PAUSE.REPORT.STARTED_AT'),
  t('AGENT_PAUSE.REPORT.DURATION'),
  '',
]);

const summaryHeaders = computed(() => [
  t('AGENT_PAUSE.REPORT.AGENT'),
  t('AGENT_PAUSE.REPORT.BREAKS'),
  t('AGENT_PAUSE.REPORT.TOTAL_TIME'),
  t('AGENT_PAUSE.REPORT.EXCEEDED_COUNT'),
]);

const historyColumns = computed(() => [
  { header: t('AGENT_PAUSE.REPORT.AGENT'), value: pause => pause.user_name },
  { header: t('AGENT_PAUSE.REPORT.REASON'), value: pause => pause.reason_name },
  {
    header: t('AGENT_PAUSE.REPORT.STARTED_AT'),
    value: pause => formatTime(pause.started_at),
  },
  {
    header: t('AGENT_PAUSE.REPORT.ENDED_AT'),
    value: pause =>
      pause.ended_at
        ? formatTime(pause.ended_at)
        : t('AGENT_PAUSE.REPORT.IN_PROGRESS'),
  },
  { header: t('AGENT_PAUSE.REPORT.DURATION'), value: durationLabel },
  {
    header: t('AGENT_PAUSE.REPORT.LIMIT'),
    value: pause => pause.max_duration_minutes || '',
  },
  {
    header: t('AGENT_PAUSE.REPORT.ENDED_BY'),
    value: pause => pause.ended_by_name || '',
  },
  {
    header: t('AGENT_PAUSE.REPORT.EXCEEDED'),
    value: pause => (isPauseOverLimit(pause, now.value) ? '✓' : ''),
  },
]);

const historyHeaders = computed(() =>
  historyColumns.value.map(column => column.header)
);

const fetchActivePauses = async () => {
  const response = await AgentPausesAPI.getActive();
  activePauses.value = response.data.payload;
};

const fetchReport = async () => {
  const since = new Date(`${fromDate.value}T00:00:00`);
  const until = new Date(`${toDate.value}T23:59:59`);
  if (
    since > until ||
    differenceInCalendarDays(until, since) >= MAX_REPORT_RANGE_DAYS
  ) {
    useAlert(t('AGENT_PAUSE.REPORT.RANGE_ERROR'));
    return;
  }

  isLoading.value = true;
  try {
    const response = await AgentPausesAPI.getReport({
      since: Math.floor(since.getTime() / 1000),
      until: Math.floor(until.getTime() / 1000),
      userId: selectedUserId.value,
      pauseReasonId: selectedReasonId.value,
    });
    pauses.value = response.data.payload;
  } catch (error) {
    useAlert(t('AGENT_PAUSE.REPORT.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const endPauseForAgent = async pause => {
  try {
    await AgentPausesAPI.finish(pause.id);
    await Promise.all([fetchActivePauses(), fetchReport()]);
  } catch (error) {
    useAlert(t('AGENT_PAUSE.ACTIVE.END_ERROR'));
  }
};

const exportCsv = () => {
  const csv = rowsToCsv(pauses.value, historyColumns.value);
  downloadCsvFile(`pausas-${fromDate.value}-${toDate.value}.csv`, csv);
};

useIntervalFn(() => {
  now.value = Date.now();
}, PAUSE_CLOCK_TICK_MS);

useIntervalFn(() => {
  fetchActivePauses().catch(() => {});
}, PAUSE_STATUS_POLL_INTERVAL_MS);

onMounted(async () => {
  fetchReport();
  const [agentsResponse, reasonsResponse] = await Promise.all([
    AgentsAPI.get(),
    PauseReasonsAPI.get(),
    fetchActivePauses(),
  ]);
  agents.value = agentsResponse.data;
  reasons.value = reasonsResponse.data.payload;
});
</script>

<template>
  <div class="flex flex-col gap-8">
    <ReportHeader
      :header-title="$t('AGENT_PAUSE.REPORT.HEADER')"
      :header-description="$t('AGENT_PAUSE.REPORT.DESCRIPTION')"
    />

    <section class="flex flex-col gap-3">
      <h2 class="text-heading-2 text-n-slate-12">
        {{ $t('AGENT_PAUSE.REPORT.ON_BREAK_NOW') }}
      </h2>
      <p v-if="!activePauses.length" class="text-body-main text-n-slate-11">
        {{ $t('AGENT_PAUSE.REPORT.NOBODY_ON_BREAK') }}
      </p>
      <BaseTable v-else :headers="activeHeaders" :items="activePauses">
        <template #row="{ items }">
          <BaseTableRow v-for="pause in items" :key="pause.id" :item="pause">
            <template #default>
              <BaseTableCell class="w-full">
                {{ pause.user_name }}
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap">
                {{ pause.reason_name }}
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap">
                {{ formatTime(pause.started_at) }}
              </BaseTableCell>
              <BaseTableCell
                class="whitespace-nowrap tabular-nums"
                :class="
                  isPauseOverLimit(pause, now)
                    ? 'text-n-ruby-11'
                    : 'text-n-slate-12'
                "
              >
                {{ durationLabel(pause) }}
              </BaseTableCell>
              <BaseTableCell align="end">
                <Button
                  :label="$t('AGENT_PAUSE.REPORT.END_FOR_AGENT')"
                  slate
                  sm
                  faded
                  @click="endPauseForAgent(pause)"
                />
              </BaseTableCell>
            </template>
          </BaseTableRow>
        </template>
      </BaseTable>
    </section>

    <section class="flex flex-wrap items-end gap-3">
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('AGENT_PAUSE.REPORT.FROM') }}
        <input v-model="fromDate" type="date" class="!mb-0" />
      </label>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('AGENT_PAUSE.REPORT.TO') }}
        <input v-model="toDate" type="date" class="!mb-0" />
      </label>
      <Select v-model="selectedUserId" :options="agentOptions" />
      <Select v-model="selectedReasonId" :options="reasonOptions" />
      <Button
        :label="$t('AGENT_PAUSE.REPORT.APPLY')"
        :is-loading="isLoading"
        sm
        @click="fetchReport"
      />
      <Button
        :label="$t('AGENT_PAUSE.REPORT.EXPORT')"
        :disabled="!pauses.length"
        icon="i-lucide-download"
        slate
        sm
        faded
        @click="exportCsv"
      />
    </section>

    <section class="flex flex-col gap-3">
      <h2 class="text-heading-2 text-n-slate-12">
        {{ $t('AGENT_PAUSE.REPORT.SUMMARY') }}
      </h2>
      <BaseTable
        :headers="summaryHeaders"
        :items="summary"
        :no-data-message="$t('AGENT_PAUSE.REPORT.EMPTY')"
      >
        <template #row="{ items }">
          <BaseTableRow v-for="row in items" :key="row.userId" :item="row">
            <template #default>
              <BaseTableCell class="w-full">{{ row.userName }}</BaseTableCell>
              <BaseTableCell>{{ row.count }}</BaseTableCell>
              <BaseTableCell class="whitespace-nowrap tabular-nums">
                {{ formatDuration(row.totalSeconds) }}
              </BaseTableCell>
              <BaseTableCell
                :class="
                  row.exceededCount ? 'text-n-ruby-11' : 'text-n-slate-12'
                "
              >
                {{ row.exceededCount }}
              </BaseTableCell>
            </template>
          </BaseTableRow>
        </template>
      </BaseTable>
    </section>

    <section class="flex flex-col gap-3">
      <h2 class="text-heading-2 text-n-slate-12">
        {{ $t('AGENT_PAUSE.REPORT.HISTORY') }}
      </h2>
      <BaseTable
        :headers="historyHeaders"
        :items="pauses"
        :no-data-message="$t('AGENT_PAUSE.REPORT.EMPTY')"
      >
        <template #row="{ items }">
          <BaseTableRow
            v-for="pause in items"
            :key="pause.id"
            :item="pause"
            :class="{ 'bg-n-ruby-2': isPauseOverLimit(pause, now) }"
          >
            <template #default>
              <BaseTableCell
                v-for="(column, index) in historyColumns"
                :key="index"
                class="whitespace-nowrap"
              >
                {{ column.value(pause) }}
              </BaseTableCell>
            </template>
          </BaseTableRow>
        </template>
      </BaseTable>
    </section>
  </div>
</template>
