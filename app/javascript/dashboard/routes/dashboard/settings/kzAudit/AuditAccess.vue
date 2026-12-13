<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import format from 'date-fns/format';
import fromUnixTime from 'date-fns/fromUnixTime';
import subDays from 'date-fns/subDays';
import { useAlert } from 'dashboard/composables';
import KzAuditAPI from 'dashboard/api/kzAudit';
import { downloadCsvFile } from 'dashboard/helper/downloadHelper';
import { rowsToCsv } from 'dashboard/helper/reportExport';
import Button from 'dashboard/components-next/button/Button.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import {
  BaseTable,
  BaseTableRow,
  BaseTableCell,
} from 'dashboard/components-next/table';

// "Auditoria" › Acessos: sign-in attempts of the account's users, successful or not
const props = defineProps({
  agents: { type: Array, default: () => [] },
});

const DATE_INPUT_FORMAT = 'yyyy-MM-dd';
const DATE_TIME_FORMAT = 'dd/MM/yyyy HH:mm:ss';
const DEFAULT_RANGE_DAYS = 7;
const ALL_OPTION = '';

const { t } = useI18n();

const logs = ref([]);
const page = ref(1);
const hasMore = ref(false);
const isLoading = ref(false);
const fromDate = ref(
  format(subDays(new Date(), DEFAULT_RANGE_DAYS - 1), DATE_INPUT_FORMAT)
);
const toDate = ref(format(new Date(), DATE_INPUT_FORMAT));
const userId = ref(ALL_OPTION);
const status = ref(ALL_OPTION);
const loginMethod = ref(ALL_OPTION);
const search = ref('');

const formatTime = timestamp =>
  format(fromUnixTime(timestamp), DATE_TIME_FORMAT);
const statusLabel = log =>
  log.success ? t('KZ_AUDIT.ACCESS.SUCCESS') : t('KZ_AUDIT.ACCESS.FAILURE');
const methodLabel = log => t(`KZ_AUDIT.ACCESS.METHODS.${log.login_method}`);
const reasonLabel = log =>
  log.failure_reason ? t(`KZ_AUDIT.ACCESS.REASONS.${log.failure_reason}`) : '';

const userOptions = computed(() => [
  { value: ALL_OPTION, label: t('KZ_AUDIT.ALL_USERS') },
  ...props.agents.map(agent => ({ value: agent.id, label: agent.name })),
]);
const statusOptions = computed(() => [
  { value: ALL_OPTION, label: t('KZ_AUDIT.ACCESS.ALL_STATUS') },
  { value: 'true', label: t('KZ_AUDIT.ACCESS.SUCCESS') },
  { value: 'false', label: t('KZ_AUDIT.ACCESS.FAILURE') },
]);
const methodOptions = computed(() => [
  { value: ALL_OPTION, label: t('KZ_AUDIT.ACCESS.ALL_METHODS') },
  { value: 'password', label: t('KZ_AUDIT.ACCESS.METHODS.password') },
  { value: 'sso', label: t('KZ_AUDIT.ACCESS.METHODS.sso') },
]);

const columns = computed(() => [
  { header: t('KZ_AUDIT.DATE'), value: log => formatTime(log.created_at) },
  { header: t('KZ_AUDIT.USER'), value: log => log.user_name || log.email },
  { header: t('KZ_AUDIT.ACCESS.EMAIL'), value: log => log.email },
  { header: t('KZ_AUDIT.IP'), value: log => log.remote_ip },
  { header: t('KZ_AUDIT.ACCESS.STATUS'), value: statusLabel },
  { header: t('KZ_AUDIT.ACCESS.METHOD'), value: methodLabel },
  { header: t('KZ_AUDIT.ACCESS.REASON'), value: reasonLabel },
  { header: t('KZ_AUDIT.ACCESS.BROWSER'), value: log => log.user_agent },
]);
const headers = computed(() => columns.value.map(column => column.header));

const queryParams = () => ({
  since: Math.floor(new Date(`${fromDate.value}T00:00:00`).getTime() / 1000),
  until: Math.floor(new Date(`${toDate.value}T23:59:59`).getTime() / 1000),
  user_id: userId.value || undefined,
  success: status.value || undefined,
  login_method: loginMethod.value || undefined,
  q: search.value.trim() || undefined,
});

const load = async (nextPage = 1) => {
  isLoading.value = true;
  try {
    const { data } = await KzAuditAPI.getAccess({
      ...queryParams(),
      page: nextPage,
    });
    logs.value =
      nextPage === 1 ? data.payload : [...logs.value, ...data.payload];
    page.value = nextPage;
    hasMore.value = data.meta.has_more;
  } catch (error) {
    useAlert(error?.response?.data?.error || t('KZ_AUDIT.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const exportCsv = async () => {
  try {
    const { data } = await KzAuditAPI.getAccess({
      ...queryParams(),
      export: true,
    });
    downloadCsvFile(
      `acessos-${fromDate.value}-${toDate.value}.csv`,
      rowsToCsv(data.payload, columns.value)
    );
  } catch (error) {
    useAlert(t('KZ_AUDIT.LOAD_ERROR'));
  }
};

onMounted(() => load());
</script>

<template>
  <div class="flex flex-col gap-4">
    <section class="flex flex-wrap items-end gap-3">
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('KZ_AUDIT.FROM') }}
        <input v-model="fromDate" type="date" class="!mb-0" />
      </label>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('KZ_AUDIT.TO') }}
        <input v-model="toDate" type="date" class="!mb-0" />
      </label>
      <Select v-model="userId" :options="userOptions" />
      <Select v-model="status" :options="statusOptions" />
      <Select v-model="loginMethod" :options="methodOptions" />
      <input
        v-model="search"
        type="text"
        class="!mb-0 !w-48"
        :placeholder="$t('KZ_AUDIT.ACCESS.SEARCH')"
      />
      <Button
        :label="$t('KZ_AUDIT.APPLY')"
        :is-loading="isLoading"
        sm
        @click="load(1)"
      />
      <Button
        :label="$t('KZ_AUDIT.EXPORT')"
        :disabled="!logs.length"
        icon="i-lucide-download"
        slate
        sm
        faded
        @click="exportCsv"
      />
    </section>

    <BaseTable
      :headers="headers"
      :items="logs"
      :no-data-message="$t('KZ_AUDIT.EMPTY')"
    >
      <template #row="{ items }">
        <BaseTableRow v-for="log in items" :key="log.id" :item="log">
          <template #default>
            <BaseTableCell
              v-for="(column, index) in columns"
              :key="index"
              class="whitespace-nowrap"
              :class="{
                'text-n-ruby-11': index === 4 && !log.success,
                'max-w-64 truncate': index === 7,
              }"
            >
              {{ column.value(log) }}
            </BaseTableCell>
          </template>
        </BaseTableRow>
      </template>
    </BaseTable>

    <div v-if="hasMore" class="flex justify-center">
      <Button
        :label="$t('KZ_AUDIT.LOAD_MORE')"
        :is-loading="isLoading"
        slate
        faded
        sm
        @click="load(page + 1)"
      />
    </div>
  </div>
</template>
