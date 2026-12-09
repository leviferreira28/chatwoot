<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute } from 'vue-router';
import format from 'date-fns/format';
import fromUnixTime from 'date-fns/fromUnixTime';
import subDays from 'date-fns/subDays';
import differenceInCalendarDays from 'date-fns/differenceInCalendarDays';
import { useAlert } from 'dashboard/composables';
import CallLogsAPI from 'dashboard/api/callLogs';
import AgentsAPI from 'dashboard/api/agents';
import { downloadCsvFile } from 'dashboard/helper/downloadHelper';
import { formatDuration, rowsToCsv } from 'dashboard/helper/reportExport';
import {
  MAX_CALL_REPORT_RANGE_DAYS,
  summarizeCallsByAgent,
} from 'dashboard/helper/callReport';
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
const route = useRoute();

const calls = ref([]);
const agents = ref([]);
const isLoading = ref(false);
const fromDate = ref(
  format(subDays(new Date(), DEFAULT_RANGE_DAYS - 1), DATE_INPUT_FORMAT)
);
const toDate = ref(format(new Date(), DATE_INPUT_FORMAT));
const selectedUserId = ref(ALL_OPTION);
const selectedDirection = ref(ALL_OPTION);
const selectedStatus = ref(ALL_OPTION);

const formatTime = timestamp =>
  format(fromUnixTime(timestamp), DATE_TIME_FORMAT);
const directionLabels = computed(() => ({
  inbound: t('SOFTPHONE.REPORT.DIRECTIONS.inbound'),
  outbound: t('SOFTPHONE.REPORT.DIRECTIONS.outbound'),
}));
const statusLabels = computed(() => ({
  answered: t('SOFTPHONE.REPORT.STATUSES.answered'),
  missed: t('SOFTPHONE.REPORT.STATUSES.missed'),
}));
const directionLabel = call => directionLabels.value[call.direction];
const statusLabel = call => statusLabels.value[call.status];

const conversationRoute = call => ({
  name: 'inbox_conversation',
  params: {
    accountId: route.params.accountId,
    conversation_id: call.conversation_id,
  },
});

const agentOptions = computed(() => [
  { value: ALL_OPTION, label: t('SOFTPHONE.REPORT.ALL_AGENTS') },
  ...agents.value.map(agent => ({ value: agent.id, label: agent.name })),
]);

const directionOptions = computed(() => [
  { value: ALL_OPTION, label: t('SOFTPHONE.REPORT.ALL_DIRECTIONS') },
  { value: 'outbound', label: directionLabels.value.outbound },
  { value: 'inbound', label: directionLabels.value.inbound },
]);

const statusOptions = computed(() => [
  { value: ALL_OPTION, label: t('SOFTPHONE.REPORT.ALL_STATUSES') },
  { value: 'answered', label: statusLabels.value.answered },
  { value: 'missed', label: statusLabels.value.missed },
]);

const summary = computed(() => summarizeCallsByAgent(calls.value));

const summaryHeaders = computed(() => [
  t('SOFTPHONE.REPORT.AGENT'),
  t('SOFTPHONE.REPORT.MADE'),
  t('SOFTPHONE.REPORT.RECEIVED'),
  t('SOFTPHONE.REPORT.MISSED'),
  t('SOFTPHONE.REPORT.TALK_TIME'),
]);

const csvColumns = computed(() => [
  {
    header: t('SOFTPHONE.REPORT.STARTED_AT'),
    value: call => formatTime(call.started_at),
  },
  { header: t('SOFTPHONE.REPORT.AGENT'), value: call => call.user_name },
  { header: t('SOFTPHONE.REPORT.DIRECTION'), value: directionLabel },
  { header: t('SOFTPHONE.REPORT.NUMBER'), value: call => call.phone },
  { header: t('SOFTPHONE.REPORT.CONTACT'), value: call => call.contact_name },
  { header: t('SOFTPHONE.REPORT.STATUS'), value: statusLabel },
  {
    header: t('SOFTPHONE.REPORT.DURATION'),
    value: call => formatDuration(call.duration_seconds),
  },
  {
    header: t('SOFTPHONE.REPORT.RECORDING'),
    value: call => call.recording_url,
  },
  {
    header: t('SOFTPHONE.REPORT.TRANSCRIPTION'),
    value: call => call.transcription,
  },
]);

// The transcription goes in a tooltip and the CSV, not in its own column
const historyHeaders = computed(() =>
  csvColumns.value.slice(0, -1).map(column => column.header)
);

const fetchReport = async () => {
  const since = new Date(`${fromDate.value}T00:00:00`);
  const until = new Date(`${toDate.value}T23:59:59`);
  if (
    since > until ||
    differenceInCalendarDays(until, since) >= MAX_CALL_REPORT_RANGE_DAYS
  ) {
    useAlert(t('SOFTPHONE.REPORT.RANGE_ERROR'));
    return;
  }

  isLoading.value = true;
  try {
    const response = await CallLogsAPI.getReport({
      since: Math.floor(since.getTime() / 1000),
      until: Math.floor(until.getTime() / 1000),
      userId: selectedUserId.value,
      direction: selectedDirection.value,
      status: selectedStatus.value,
    });
    calls.value = response.data.payload;
  } catch (error) {
    useAlert(t('SOFTPHONE.REPORT.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const exportCsv = () => {
  const csv = rowsToCsv(calls.value, csvColumns.value);
  downloadCsvFile(`ligacoes-${fromDate.value}-${toDate.value}.csv`, csv);
};

onMounted(async () => {
  fetchReport();
  const response = await AgentsAPI.get();
  agents.value = response.data;
});
</script>

<template>
  <div class="flex flex-col gap-8">
    <ReportHeader
      :header-title="$t('SOFTPHONE.REPORT.HEADER')"
      :header-description="$t('SOFTPHONE.REPORT.DESCRIPTION')"
    />

    <section class="flex flex-wrap items-end gap-3">
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('SOFTPHONE.REPORT.FROM') }}
        <input v-model="fromDate" type="date" class="!mb-0" />
      </label>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('SOFTPHONE.REPORT.TO') }}
        <input v-model="toDate" type="date" class="!mb-0" />
      </label>
      <Select v-model="selectedUserId" :options="agentOptions" />
      <Select v-model="selectedDirection" :options="directionOptions" />
      <Select v-model="selectedStatus" :options="statusOptions" />
      <Button
        :label="$t('SOFTPHONE.REPORT.APPLY')"
        :is-loading="isLoading"
        sm
        @click="fetchReport"
      />
      <Button
        :label="$t('SOFTPHONE.REPORT.EXPORT')"
        :disabled="!calls.length"
        icon="i-lucide-download"
        slate
        sm
        faded
        @click="exportCsv"
      />
    </section>

    <section class="flex flex-col gap-3">
      <h2 class="text-heading-2 text-n-slate-12">
        {{ $t('SOFTPHONE.REPORT.SUMMARY') }}
      </h2>
      <BaseTable
        :headers="summaryHeaders"
        :items="summary"
        :no-data-message="$t('SOFTPHONE.REPORT.EMPTY')"
      >
        <template #row="{ items }">
          <BaseTableRow v-for="row in items" :key="row.userId" :item="row">
            <template #default>
              <BaseTableCell class="w-full">{{ row.userName }}</BaseTableCell>
              <BaseTableCell>{{ row.outbound }}</BaseTableCell>
              <BaseTableCell>{{ row.inbound }}</BaseTableCell>
              <BaseTableCell
                :class="row.missed ? 'text-n-ruby-11' : 'text-n-slate-12'"
              >
                {{ row.missed }}
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap tabular-nums">
                {{ formatDuration(row.totalSeconds) }}
              </BaseTableCell>
            </template>
          </BaseTableRow>
        </template>
      </BaseTable>
    </section>

    <section class="flex flex-col gap-3">
      <h2 class="text-heading-2 text-n-slate-12">
        {{ $t('SOFTPHONE.REPORT.HISTORY') }}
      </h2>
      <BaseTable
        :headers="historyHeaders"
        :items="calls"
        :no-data-message="$t('SOFTPHONE.REPORT.EMPTY')"
      >
        <template #row="{ items }">
          <BaseTableRow v-for="call in items" :key="call.id" :item="call">
            <template #default>
              <BaseTableCell class="whitespace-nowrap">
                {{ formatTime(call.started_at) }}
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap">
                {{ call.user_name }}
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap">
                {{ directionLabel(call) }}
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap tabular-nums">
                {{ call.phone }}
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap">
                <router-link
                  v-if="call.conversation_id"
                  :to="conversationRoute(call)"
                  :title="$t('SOFTPHONE.REPORT.OPEN_CONVERSATION')"
                  class="text-n-blue-11 hover:underline"
                >
                  {{ call.contact_name }}
                </router-link>
              </BaseTableCell>
              <BaseTableCell
                class="whitespace-nowrap"
                :class="
                  call.status === 'missed'
                    ? 'text-n-ruby-11'
                    : 'text-n-slate-12'
                "
              >
                {{ statusLabel(call) }}
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap tabular-nums">
                {{ formatDuration(call.duration_seconds) }}
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap">
                <a
                  v-if="call.recording_url"
                  :href="call.recording_url"
                  target="_blank"
                  rel="noopener noreferrer"
                  class="text-n-blue-11 hover:underline"
                >
                  {{ $t('SOFTPHONE.REPORT.LISTEN') }}
                </a>
                <span
                  v-if="call.transcription"
                  v-tooltip.left="call.transcription"
                  class="i-lucide-file-text size-4 ms-2 align-middle text-n-slate-11 cursor-help"
                />
              </BaseTableCell>
            </template>
          </BaseTableRow>
        </template>
      </BaseTable>
    </section>
  </div>
</template>
