<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import format from 'date-fns/format';
import subDays from 'date-fns/subDays';
import parseISO from 'date-fns/parseISO';
import differenceInCalendarDays from 'date-fns/differenceInCalendarDays';
import { useAlert } from 'dashboard/composables';
import MetaReportsAPI from 'dashboard/api/metaReports';
import {
  dailyBars,
  formatUsd,
  linkedShare,
  officialTotal,
} from 'dashboard/helper/metaReport';
import ReportHeader from './components/ReportHeader.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';

// "Relatórios › Meta": what the official WhatsApp inboxes sent, through the linked session
// (free at Meta) or the official API (charged per delivered message), the estimated cost
// and what the hybrid mode saved
const DATE_INPUT_FORMAT = 'yyyy-MM-dd';
const DEFAULT_RANGE_DAYS = 30;
const MAX_RANGE_DAYS = 92;
const ALL_INBOXES = '';
const CATEGORY_KEYS = ['SERVICE', 'UTILITY', 'MARKETING', 'AUTHENTICATION'];

const { t } = useI18n();

const report = ref(null);
const isLoading = ref(false);
const fromDate = ref(
  format(subDays(new Date(), DEFAULT_RANGE_DAYS - 1), DATE_INPUT_FORMAT)
);
const toDate = ref(format(new Date(), DATE_INPUT_FORMAT));
const selectedInboxId = ref(ALL_INBOXES);

const inboxOptions = computed(() => [
  { value: ALL_INBOXES, label: t('META_REPORT.ALL_INBOXES') },
  ...(report.value?.inboxes || []).map(inbox => ({
    value: inbox.id,
    label: inbox.name,
  })),
]);

const officialCount = computed(() => officialTotal(report.value?.official));
const share = computed(() =>
  linkedShare(report.value?.linked || 0, report.value?.official)
);
const days = computed(() => dailyBars(report.value?.daily || []));
const categories = computed(() =>
  CATEGORY_KEYS.map(key => ({
    key,
    total: report.value?.official?.[key] || 0,
    rate: report.value?.rates?.usd?.[key] || 0,
  }))
);
const cards = computed(() => [
  {
    key: 'linked',
    label: t('META_REPORT.CARDS.LINKED'),
    value: report.value?.linked || 0,
    help: t('META_REPORT.HELP.LINKED'),
  },
  {
    key: 'official',
    label: t('META_REPORT.CARDS.OFFICIAL'),
    value: officialCount.value,
    help: t('META_REPORT.HELP.OFFICIAL'),
  },
  {
    key: 'share',
    label: t('META_REPORT.CARDS.SHARE'),
    value: `${share.value}%`,
    help: t('META_REPORT.HELP.SHARE'),
  },
  {
    key: 'cost',
    label: t('META_REPORT.CARDS.COST'),
    value: formatUsd(report.value?.cost_usd),
    help: t('META_REPORT.HELP.COST'),
  },
  {
    key: 'saving',
    label: t('META_REPORT.CARDS.SAVING'),
    value: formatUsd(report.value?.saving_usd),
    help: t('META_REPORT.HELP.SAVING'),
    highlight: true,
  },
  {
    key: 'failed',
    label: t('META_REPORT.CARDS.FAILED'),
    value: report.value?.failed?.total || 0,
    help: t('META_REPORT.HELP.FAILED', {
      count: report.value?.failed?.undeliverable || 0,
    }),
  },
]);

const formatDay = day => format(parseISO(day), 'dd/MM');

const fetchReport = async () => {
  const since = new Date(`${fromDate.value}T00:00:00`);
  const until = new Date(`${toDate.value}T23:59:59`);
  if (
    since > until ||
    differenceInCalendarDays(until, since) >= MAX_RANGE_DAYS
  ) {
    useAlert(t('META_REPORT.RANGE_ERROR'));
    return;
  }
  isLoading.value = true;
  try {
    const response = await MetaReportsAPI.getReport({
      since: Math.floor(since.getTime() / 1000),
      until: Math.floor(until.getTime() / 1000),
      inboxId: selectedInboxId.value,
    });
    report.value = response.data;
  } catch (error) {
    useAlert(t('META_REPORT.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
};

onMounted(fetchReport);
</script>

<template>
  <div class="flex flex-col gap-8">
    <ReportHeader
      :header-title="$t('META_REPORT.HEADER')"
      :header-description="$t('META_REPORT.DESCRIPTION')"
    />

    <section class="flex flex-wrap items-end gap-3">
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('META_REPORT.FROM') }}
        <input v-model="fromDate" type="date" class="!mb-0" />
      </label>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('META_REPORT.TO') }}
        <input v-model="toDate" type="date" class="!mb-0" />
      </label>
      <Select v-model="selectedInboxId" :options="inboxOptions" />
      <Button
        :label="$t('META_REPORT.APPLY')"
        :is-loading="isLoading"
        sm
        @click="fetchReport"
      />
    </section>

    <section class="grid grid-cols-2 lg:grid-cols-3 gap-3">
      <div
        v-for="card in cards"
        :key="card.key"
        class="flex flex-col gap-1 p-4 rounded-xl outline outline-1 -outline-offset-1"
        :class="
          card.highlight
            ? 'bg-n-teal-2 outline-n-teal-6'
            : 'bg-n-solid-2 outline-n-weak'
        "
      >
        <span class="flex items-center gap-1 text-label-small text-n-slate-11">
          {{ card.label }}
          <HelpTip :text="card.help" />
        </span>
        <span
          class="text-heading-1 tabular-nums"
          :class="card.highlight ? 'text-n-teal-11' : 'text-n-slate-12'"
        >
          {{ card.value }}
        </span>
      </div>
    </section>

    <section class="flex flex-col gap-3">
      <h2 class="text-heading-2 text-n-slate-12">
        {{ $t('META_REPORT.DAILY') }}
      </h2>
      <div class="flex items-center gap-4 text-label-small text-n-slate-11">
        <span class="flex items-center gap-1.5">
          <span class="size-2.5 rounded-sm bg-n-teal-9" />
          {{ $t('META_REPORT.CARDS.LINKED') }}
        </span>
        <span class="flex items-center gap-1.5">
          <span class="size-2.5 rounded-sm bg-n-blue-9" />
          {{ $t('META_REPORT.CARDS.OFFICIAL') }}
        </span>
      </div>
      <p v-if="!days.length" class="text-body-main text-n-slate-11">
        {{ $t('META_REPORT.EMPTY') }}
      </p>
      <ul v-else class="flex flex-col gap-1.5 m-0 p-0 list-none">
        <li
          v-for="day in days"
          :key="day.day"
          class="grid grid-cols-[3.5rem_1fr_5rem] items-center gap-3"
        >
          <span class="text-label-small text-n-slate-11 tabular-nums">
            {{ formatDay(day.day) }}
          </span>
          <span class="flex h-3 rounded-sm overflow-hidden bg-n-alpha-1">
            <span
              class="h-full bg-n-teal-9"
              :style="{ width: `${day.linkedPercent}%` }"
            />
            <span
              class="h-full bg-n-blue-9"
              :style="{ width: `${day.officialPercent}%` }"
            />
          </span>
          <span class="text-label-small text-n-slate-12 tabular-nums">
            {{
              $t('META_REPORT.DAY_TOTALS', {
                linked: day.linked,
                official: day.official,
              })
            }}
          </span>
        </li>
      </ul>
    </section>

    <section class="flex flex-col gap-3">
      <h2 class="text-heading-2 text-n-slate-12">
        {{ $t('META_REPORT.CATEGORIES') }}
      </h2>
      <ul class="flex flex-col gap-1 m-0 p-0 list-none">
        <li
          v-for="category in categories"
          :key="category.key"
          class="flex items-center justify-between gap-3 px-3 py-2 rounded-lg bg-n-solid-2"
        >
          <span class="text-body-main text-n-slate-12">
            {{ $t(`META_REPORT.CATEGORY.${category.key}`) }}
          </span>
          <span class="text-body-main text-n-slate-11 tabular-nums">
            {{
              $t('META_REPORT.COUNT_TIMES_RATE', {
                count: category.total,
                rate: formatUsd(category.rate, 5),
              })
            }}
          </span>
        </li>
      </ul>
      <p v-if="report" class="text-label-small text-n-slate-11">
        {{ $t('META_REPORT.RATES_NOTE', { date: report.rates.effective_on }) }}
      </p>
    </section>
  </div>
</template>
