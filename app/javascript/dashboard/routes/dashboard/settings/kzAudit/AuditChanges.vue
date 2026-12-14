<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import format from 'date-fns/format';
import fromUnixTime from 'date-fns/fromUnixTime';
import subDays from 'date-fns/subDays';
import { useAlert } from 'dashboard/composables';
import KzAuditAPI from 'dashboard/api/kzAudit';
import { downloadCsvFile } from 'dashboard/helper/downloadHelper';
import { rowsToCsv } from 'dashboard/helper/reportExport';
import {
  AUDIT_ACTIONS,
  AUDIT_SCREENS,
  auditDetailRows,
  auditDetailsText,
} from 'dashboard/helper/kzAudit';
import Button from 'dashboard/components-next/button/Button.vue';
import Select from 'dashboard/components-next/select/Select.vue';

// "Auditoria" › Alterações: who created, changed or deleted what, from which IP, and each
// field before and after (opening the row)
const props = defineProps({
  agents: { type: Array, default: () => [] },
});

const DATE_INPUT_FORMAT = 'yyyy-MM-dd';
const DATE_TIME_FORMAT = 'dd/MM/yyyy HH:mm:ss';
const DEFAULT_RANGE_DAYS = 7;
// One record's history ("Auditar" buttons) looks back a year
const RECORD_RANGE_DAYS = 365;
const ALL_OPTION = '';

const { t } = useI18n();
const route = useRoute();
const router = useRouter();

// Set by an "Auditar" button: only this record's entries
const recordFilter = computed(() =>
  route.query.record_id
    ? {
        type: route.query.record_type,
        id: route.query.record_id,
        label: route.query.record_label || `#${route.query.record_id}`,
      }
    : null
);

const entries = ref([]);
const page = ref(1);
const hasMore = ref(false);
const isLoading = ref(false);
const openedId = ref(null);
const fromDate = ref(
  format(
    subDays(
      new Date(),
      (route.query.record_id ? RECORD_RANGE_DAYS : DEFAULT_RANGE_DAYS) - 1
    ),
    DATE_INPUT_FORMAT
  )
);
const toDate = ref(format(new Date(), DATE_INPUT_FORMAT));
const userId = ref(ALL_OPTION);
const action = ref(ALL_OPTION);
const screen = ref(ALL_OPTION);
const ip = ref('');

const formatTime = timestamp =>
  format(fromUnixTime(timestamp), DATE_TIME_FORMAT);
const actionLabel = key => t(`KZ_AUDIT.ACTIONS.${key}`, key);
const screenLabel = key => t(`KZ_AUDIT.SCREENS.${key}`, key);
const userLabel = entry => entry.user_name || t('KZ_AUDIT.SYSTEM');

const userOptions = computed(() => [
  { value: ALL_OPTION, label: t('KZ_AUDIT.ALL_USERS') },
  ...props.agents.map(agent => ({ value: agent.id, label: agent.name })),
]);
const actionOptions = computed(() => [
  { value: ALL_OPTION, label: t('KZ_AUDIT.ALL_ACTIONS') },
  ...AUDIT_ACTIONS.map(key => ({ value: key, label: actionLabel(key) })),
]);
const screenOptions = computed(() => [
  { value: ALL_OPTION, label: t('KZ_AUDIT.ALL_SCREENS') },
  ...AUDIT_SCREENS.map(key => ({ value: key, label: screenLabel(key) })),
]);

const queryParams = () => ({
  since: Math.floor(new Date(`${fromDate.value}T00:00:00`).getTime() / 1000),
  until: Math.floor(new Date(`${toDate.value}T23:59:59`).getTime() / 1000),
  user_id: userId.value || undefined,
  audit_action: action.value || undefined,
  screen: screen.value || undefined,
  ip: ip.value.trim() || undefined,
  record_type: recordFilter.value?.type,
  record_id: recordFilter.value?.id,
});

const load = async (nextPage = 1) => {
  isLoading.value = true;
  try {
    const { data } = await KzAuditAPI.getChanges({
      ...queryParams(),
      page: nextPage,
    });
    entries.value =
      nextPage === 1 ? data.payload : [...entries.value, ...data.payload];
    page.value = nextPage;
    hasMore.value = data.meta.has_more;
  } catch (error) {
    useAlert(error?.response?.data?.error || t('KZ_AUDIT.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const toggle = id => {
  openedId.value = openedId.value === id ? null : id;
};

const exportCsv = async () => {
  try {
    const { data } = await KzAuditAPI.getChanges({
      ...queryParams(),
      export: true,
    });
    const columns = [
      { header: t('KZ_AUDIT.DATE'), value: row => formatTime(row.created_at) },
      { header: t('KZ_AUDIT.USER'), value: userLabel },
      { header: t('KZ_AUDIT.IP'), value: row => row.remote_ip },
      { header: t('KZ_AUDIT.ACTION'), value: row => actionLabel(row.action) },
      { header: t('KZ_AUDIT.SCREEN'), value: row => screenLabel(row.screen) },
      { header: t('KZ_AUDIT.RECORD'), value: row => row.record_label },
      {
        header: t('KZ_AUDIT.DETAILS'),
        value: row => auditDetailsText(row.details),
      },
    ];
    downloadCsvFile(
      `auditoria-${fromDate.value}-${toDate.value}.csv`,
      rowsToCsv(data.payload, columns)
    );
  } catch (error) {
    useAlert(t('KZ_AUDIT.LOAD_ERROR'));
  }
};

const clearRecordFilter = () => {
  router.replace({ name: 'kz_audit_index', query: {} });
};

watch(
  () => route.query.record_id,
  recordId => {
    const days = recordId ? RECORD_RANGE_DAYS : DEFAULT_RANGE_DAYS;
    fromDate.value = format(subDays(new Date(), days - 1), DATE_INPUT_FORMAT);
    load(1);
  }
);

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
      <Select v-model="action" :options="actionOptions" />
      <Select v-model="screen" :options="screenOptions" />
      <input
        v-model="ip"
        type="text"
        class="!mb-0 !w-36"
        :placeholder="$t('KZ_AUDIT.IP_SEARCH')"
      />
      <Button
        :label="$t('KZ_AUDIT.APPLY')"
        :is-loading="isLoading"
        sm
        @click="load(1)"
      />
      <Button
        :label="$t('KZ_AUDIT.EXPORT')"
        :disabled="!entries.length"
        icon="i-lucide-download"
        slate
        sm
        faded
        @click="exportCsv"
      />
    </section>

    <div
      v-if="recordFilter"
      class="flex flex-wrap items-center gap-2 px-3 py-2 rounded-lg bg-n-brand/10 text-body-main text-n-slate-12"
    >
      <span class="i-lucide-history size-4 text-n-brand" />
      {{ $t('KZ_AUDIT.RECORD_FILTER', { label: recordFilter.label }) }}
      <Button
        :label="$t('KZ_AUDIT.RECORD_FILTER_CLEAR')"
        icon="i-lucide-x"
        slate
        ghost
        xs
        @click="clearRecordFilter"
      />
    </div>

    <p
      v-if="!entries.length && !isLoading"
      class="text-body-main text-n-slate-11"
    >
      {{ $t('KZ_AUDIT.EMPTY') }}
    </p>
    <ul
      v-else
      class="flex flex-col divide-y divide-n-weak rounded-xl outline outline-1 outline-n-weak"
    >
      <li v-for="entry in entries" :key="entry.id">
        <button
          type="button"
          class="grid w-full grid-cols-[9rem_minmax(0,1fr)_8rem_10rem_minmax(0,1.5fr)_1rem] items-center gap-3 px-4 py-2.5 text-start text-body-main hover:bg-n-alpha-1"
          @click="toggle(entry.id)"
        >
          <span class="tabular-nums text-n-slate-11">
            {{ formatTime(entry.created_at) }}
          </span>
          <span class="flex flex-col min-w-0">
            <span class="truncate text-n-slate-12">{{ userLabel(entry) }}</span>
            <span class="truncate text-label-small text-n-slate-11">
              {{ entry.remote_ip }}
            </span>
          </span>
          <span class="text-n-slate-12">{{ actionLabel(entry.action) }}</span>
          <span class="text-n-slate-11">{{ screenLabel(entry.screen) }}</span>
          <span class="truncate text-n-slate-12">
            {{ entry.record_label }}
            <span class="text-n-slate-10">#{{ entry.record_id }}</span>
          </span>
          <span
            class="size-4 text-n-slate-10"
            :class="
              openedId === entry.id
                ? 'i-lucide-chevron-up'
                : 'i-lucide-chevron-down'
            "
          />
        </button>
        <div v-if="openedId === entry.id" class="px-4 pb-3">
          <p
            v-if="!auditDetailRows(entry.details).length"
            class="text-label-small text-n-slate-11"
          >
            {{ $t('KZ_AUDIT.NO_DETAILS') }}
          </p>
          <table v-else class="w-full text-label-small">
            <thead>
              <tr class="text-start text-n-slate-11">
                <th class="py-1 pe-3 font-medium text-start">
                  {{ $t('KZ_AUDIT.FIELD') }}
                </th>
                <th class="py-1 pe-3 font-medium text-start">
                  {{ $t('KZ_AUDIT.BEFORE') }}
                </th>
                <th class="py-1 font-medium text-start">
                  {{ $t('KZ_AUDIT.AFTER') }}
                </th>
              </tr>
            </thead>
            <tbody>
              <tr
                v-for="row in auditDetailRows(entry.details)"
                :key="row.field"
                class="align-top border-t border-n-weak"
              >
                <td class="py-1 pe-3 font-mono text-n-slate-12">
                  {{ row.field }}
                </td>
                <td class="py-1 pe-3 text-n-ruby-11 break-all">
                  {{ row.before }}
                </td>
                <td class="py-1 text-n-teal-11 break-all">{{ row.after }}</td>
              </tr>
            </tbody>
          </table>
        </div>
      </li>
    </ul>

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
