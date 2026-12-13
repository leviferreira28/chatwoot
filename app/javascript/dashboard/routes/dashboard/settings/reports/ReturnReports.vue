<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute } from 'vue-router';
import format from 'date-fns/format';
import fromUnixTime from 'date-fns/fromUnixTime';
import subDays from 'date-fns/subDays';
import differenceInCalendarDays from 'date-fns/differenceInCalendarDays';
import { useAlert } from 'dashboard/composables';
import ConversationReturnsAPI from 'dashboard/api/conversationReturns';
import AgentsAPI from 'dashboard/api/agents';
import { downloadCsvFile } from 'dashboard/helper/downloadHelper';
import { MAX_REPORT_RANGE_DAYS } from 'dashboard/helper/agentPause';
import { rowsToCsv } from 'dashboard/helper/reportExport';
import { summarizeReturnsByAgent } from 'dashboard/helper/conversationReturns';
import ReportHeader from './components/ReportHeader.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import {
  BaseTable,
  BaseTableRow,
  BaseTableCell,
} from 'dashboard/components-next/table';

// "Devoluções": conversations that went back to the queue from an agent, returned with a
// reason ("Devolver") or because the agent didn't start them in time
const DATE_INPUT_FORMAT = 'yyyy-MM-dd';
const DATE_TIME_FORMAT = 'dd/MM/yyyy HH:mm';
const DEFAULT_RANGE_DAYS = 7;
const ALL_OPTION = '';
const KINDS = { MANUAL: 'manual', TIMEOUT: 'timeout' };

const { t } = useI18n();
const route = useRoute();

const returns = ref([]);
const agents = ref([]);
const isLoading = ref(false);
const fromDate = ref(
  format(subDays(new Date(), DEFAULT_RANGE_DAYS - 1), DATE_INPUT_FORMAT)
);
const toDate = ref(format(new Date(), DATE_INPUT_FORMAT));
const selectedUserId = ref(ALL_OPTION);
const selectedKind = ref(ALL_OPTION);

const formatTime = timestamp =>
  timestamp ? format(fromUnixTime(timestamp), DATE_TIME_FORMAT) : '';

const kindLabel = item =>
  item.kind === KINDS.TIMEOUT
    ? t('CONVERSATION_QUEUE.REPORT.KIND_TIMEOUT')
    : t('CONVERSATION_QUEUE.REPORT.KIND_MANUAL');

const reasonLabel = item =>
  item.kind === KINDS.TIMEOUT
    ? t('CONVERSATION_QUEUE.REPORT.TIMEOUT_REASON')
    : item.reason;

const conversationRoute = item => ({
  name: 'inbox_conversation',
  params: {
    accountId: route.params.accountId,
    conversation_id: item.conversation_id,
  },
});

const agentOptions = computed(() => [
  { value: ALL_OPTION, label: t('CONVERSATION_QUEUE.REPORT.ALL_AGENTS') },
  ...agents.value.map(agent => ({ value: agent.id, label: agent.name })),
]);

const kindOptions = computed(() => [
  { value: ALL_OPTION, label: t('CONVERSATION_QUEUE.REPORT.ALL_KINDS') },
  { value: KINDS.MANUAL, label: t('CONVERSATION_QUEUE.REPORT.KIND_MANUAL') },
  { value: KINDS.TIMEOUT, label: t('CONVERSATION_QUEUE.REPORT.KIND_TIMEOUT') },
]);

const summary = computed(() => summarizeReturnsByAgent(returns.value));

const summaryHeaders = computed(() => [
  t('CONVERSATION_QUEUE.REPORT.AGENT'),
  t('CONVERSATION_QUEUE.REPORT.KIND_MANUAL'),
  t('CONVERSATION_QUEUE.REPORT.KIND_TIMEOUT'),
]);

const historyColumns = computed(() => [
  {
    header: t('CONVERSATION_QUEUE.REPORT.DATE'),
    value: item => formatTime(item.created_at),
  },
  {
    header: t('CONVERSATION_QUEUE.REPORT.CONVERSATION'),
    value: item => `#${item.conversation_id}`,
  },
  {
    header: t('CONVERSATION_QUEUE.REPORT.AGENT'),
    value: item => item.user_name,
  },
  {
    header: t('CONVERSATION_QUEUE.REPORT.TEAM'),
    value: item => item.team_name,
  },
  { header: t('CONVERSATION_QUEUE.REPORT.KIND'), value: kindLabel },
  { header: t('CONVERSATION_QUEUE.REPORT.REASON'), value: reasonLabel },
  {
    header: t('CONVERSATION_QUEUE.REPORT.RETURNED_BY'),
    value: item => item.returned_by_name || '',
  },
]);

const historyHeaders = computed(() =>
  historyColumns.value.map(column => column.header)
);

const fetchReport = async () => {
  const since = new Date(`${fromDate.value}T00:00:00`);
  const until = new Date(`${toDate.value}T23:59:59`);
  if (
    since > until ||
    differenceInCalendarDays(until, since) >= MAX_REPORT_RANGE_DAYS
  ) {
    useAlert(t('CONVERSATION_QUEUE.REPORT.RANGE_ERROR'));
    return;
  }

  isLoading.value = true;
  try {
    const response = await ConversationReturnsAPI.getReport({
      since: Math.floor(since.getTime() / 1000),
      until: Math.floor(until.getTime() / 1000),
      userId: selectedUserId.value,
      kind: selectedKind.value,
    });
    returns.value = response.data.payload;
  } catch (error) {
    useAlert(t('CONVERSATION_QUEUE.REPORT.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const exportCsv = () => {
  const csv = rowsToCsv(returns.value, historyColumns.value);
  downloadCsvFile(`devolucoes-${fromDate.value}-${toDate.value}.csv`, csv);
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
      :header-title="$t('CONVERSATION_QUEUE.REPORT.HEADER')"
      :header-description="$t('CONVERSATION_QUEUE.REPORT.DESCRIPTION')"
    />

    <section class="flex flex-wrap items-end gap-3">
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('CONVERSATION_QUEUE.REPORT.FROM') }}
        <input v-model="fromDate" type="date" class="!mb-0" />
      </label>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('CONVERSATION_QUEUE.REPORT.TO') }}
        <input v-model="toDate" type="date" class="!mb-0" />
      </label>
      <Select v-model="selectedUserId" :options="agentOptions" />
      <Select v-model="selectedKind" :options="kindOptions" />
      <Button
        :label="$t('CONVERSATION_QUEUE.REPORT.APPLY')"
        :is-loading="isLoading"
        sm
        @click="fetchReport"
      />
      <Button
        :label="$t('CONVERSATION_QUEUE.REPORT.EXPORT')"
        :disabled="!returns.length"
        icon="i-lucide-download"
        slate
        sm
        faded
        @click="exportCsv"
      />
    </section>

    <section class="flex flex-col gap-3">
      <h2 class="text-heading-2 text-n-slate-12">
        {{ $t('CONVERSATION_QUEUE.REPORT.SUMMARY') }}
      </h2>
      <BaseTable
        :headers="summaryHeaders"
        :items="summary"
        :no-data-message="$t('CONVERSATION_QUEUE.REPORT.EMPTY')"
      >
        <template #row="{ items }">
          <BaseTableRow v-for="row in items" :key="row.userId" :item="row">
            <template #default>
              <BaseTableCell class="w-full">{{ row.userName }}</BaseTableCell>
              <BaseTableCell>{{ row.manual }}</BaseTableCell>
              <BaseTableCell>{{ row.timeout }}</BaseTableCell>
            </template>
          </BaseTableRow>
        </template>
      </BaseTable>
    </section>

    <section class="flex flex-col gap-3">
      <h2 class="text-heading-2 text-n-slate-12">
        {{ $t('CONVERSATION_QUEUE.REPORT.HISTORY') }}
      </h2>
      <BaseTable
        :headers="historyHeaders"
        :items="returns"
        :no-data-message="$t('CONVERSATION_QUEUE.REPORT.EMPTY')"
      >
        <template #row="{ items }">
          <BaseTableRow v-for="item in items" :key="item.id" :item="item">
            <template #default>
              <BaseTableCell class="whitespace-nowrap tabular-nums">
                {{ formatTime(item.created_at) }}
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap">
                <router-link
                  v-if="item.conversation_id"
                  :to="conversationRoute(item)"
                  class="text-n-blue-11 hover:underline"
                >
                  {{ `#${item.conversation_id}` }}
                </router-link>
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap">
                {{ item.user_name }}
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap">
                {{ item.team_name }}
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap">
                {{ kindLabel(item) }}
              </BaseTableCell>
              <BaseTableCell class="min-w-48">
                {{ reasonLabel(item) }}
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap">
                {{ item.returned_by_name }}
              </BaseTableCell>
            </template>
          </BaseTableRow>
        </template>
      </BaseTable>
    </section>
  </div>
</template>
