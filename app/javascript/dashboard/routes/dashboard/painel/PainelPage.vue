<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import PainelAPI from 'dashboard/api/painel';
import {
  PERIOD_PRESETS,
  customRange,
  humanDuration,
  isValidRange,
  presetRange,
  toDateInput,
  toUnix,
} from 'dashboard/helper/painel';
import BarChart from 'shared/components/charts/BarChart.vue';
import Avatar from 'next/avatar/Avatar.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import KpiCard from './KpiCard.vue';
import DonutChart from './DonutChart.vue';
import AiHumanCard from './AiHumanCard.vue';

// Dashboard in the style of ZPRO: volume, times and shares of the period, compared with
// the period before, plus the team table for administrators
const { t } = useI18n();
const currentUser = useMapGetter('getCurrentUser');
const timezone = Intl.DateTimeFormat().resolvedOptions().timeZone;

const activePreset = ref('DAYS_7');
const fromDate = ref(toDateInput(presetRange(7).since));
const toDate = ref(toDateInput(new Date()));
const data = ref(null);
const isLoading = ref(false);

const summary = computed(() => data.value?.summary || {});
const previous = computed(() => data.value?.previous || {});
const formatNumber = value => (value ?? 0).toLocaleString();

const volumeCards = computed(() => [
  {
    key: 'total',
    icon: 'i-lucide-messages-square',
    value: formatNumber(summary.value.total),
  },
  {
    key: 'inbound',
    icon: 'i-lucide-phone-incoming',
    value: formatNumber(summary.value.inbound),
  },
  {
    key: 'outbound',
    icon: 'i-lucide-phone-outgoing',
    value: formatNumber(summary.value.outbound),
  },
  {
    key: 'new_contacts',
    icon: 'i-lucide-user-plus',
    value: formatNumber(summary.value.new_contacts),
  },
]);
const timeCards = computed(() => [
  { key: 'first_response_seconds', icon: 'i-lucide-zap' },
  { key: 'reply_seconds', icon: 'i-lucide-hourglass' },
  { key: 'resolution_seconds', icon: 'i-lucide-timer' },
]);

const teamItems = computed(() =>
  (data.value?.by_team || []).map(row => ({
    key: `team-${row.id}`,
    label: row.name || t('PAINEL.NO_TEAM'),
    count: row.count,
  }))
);
const statusItems = computed(() =>
  Object.entries(data.value?.by_status || {}).map(([status, count]) => ({
    key: status,
    label: t(`PAINEL.STATUS.${status.toUpperCase()}`),
    count,
  }))
);
const inboxItems = computed(() =>
  (data.value?.by_inbox || []).map(row => ({
    key: `inbox-${row.id}`,
    label: row.name || '—',
    count: row.count,
  }))
);
const timelineData = computed(() => {
  const rows = data.value?.timeline || [];
  return {
    categories: rows.map(row =>
      row.date.split('-').reverse().slice(0, 2).join('/')
    ),
    series: [
      {
        id: 'conversations',
        label: t('PAINEL.TIMELINE'),
        color: 'rgb(var(--blue-9))',
        data: rows.map(row => row.count),
      },
    ],
  };
});
const agents = computed(() => data.value?.agents || []);
const aiHuman = computed(() => data.value?.ai_human);
const agentTotals = computed(() =>
  agents.value.reduce(
    (totals, agent) => ({
      open_now: totals.open_now + (agent.open_now || 0),
      assigned: totals.assigned + (agent.assigned || 0),
      resolved: totals.resolved + (agent.resolved || 0),
    }),
    { open_now: 0, assigned: 0, resolved: 0 }
  )
);

const load = async range => {
  if (!isValidRange(range)) {
    useAlert(t('PAINEL.INVALID_RANGE'));
    return;
  }
  isLoading.value = true;
  try {
    const response = await PainelAPI.get({
      since: toUnix(range.since),
      until: toUnix(range.until),
      timezone,
    });
    data.value = response.data;
  } catch (error) {
    useAlert(error?.response?.data?.error || t('PAINEL.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const choosePreset = preset => {
  activePreset.value = preset.key;
  const range = presetRange(preset.days);
  fromDate.value = toDateInput(range.since);
  toDate.value = toDateInput(range.until);
  load(range);
};

const loadCustom = () => {
  activePreset.value = null;
  load(customRange(fromDate.value, toDate.value));
};

const refresh = () => {
  const preset = PERIOD_PRESETS.find(item => item.key === activePreset.value);
  if (preset) choosePreset(preset);
  else loadCustom();
};

onMounted(() => choosePreset(PERIOD_PRESETS[1]));
</script>

<template>
  <section class="flex-1 overflow-y-auto bg-n-surface-1">
    <div class="flex flex-col gap-5 max-w-7xl mx-auto p-4 md:p-6">
      <header class="flex flex-wrap items-end justify-between gap-4">
        <div>
          <h1 class="text-heading-1 text-n-slate-12">
            {{ $t('PAINEL.GREETING', { name: currentUser.name }) }}
          </h1>
          <p class="mb-0 text-body-main text-n-slate-11">
            {{ $t('PAINEL.SUBTITLE') }}
          </p>
        </div>
        <div class="flex flex-col items-end gap-2" data-tour="painel-period">
          <div class="flex flex-wrap items-center gap-1">
            <button
              v-for="preset in PERIOD_PRESETS"
              :key="preset.key"
              type="button"
              class="h-8 px-3 rounded-lg text-label-small outline outline-1 -outline-offset-1"
              :class="
                activePreset === preset.key
                  ? 'bg-n-brand text-white outline-transparent'
                  : 'text-n-slate-12 outline-n-weak hover:bg-n-alpha-1'
              "
              @click="choosePreset(preset)"
            >
              {{ $t(`PAINEL.PRESETS.${preset.key}`) }}
            </button>
            <Button
              v-tooltip.top="$t('PAINEL.REFRESH')"
              icon="i-lucide-refresh-cw"
              slate
              faded
              sm
              :is-loading="isLoading"
              @click="refresh"
            />
          </div>
          <div
            class="flex flex-wrap items-center gap-2 text-label-small text-n-slate-11"
          >
            {{ $t('PAINEL.FROM') }}
            <input
              v-model="fromDate"
              type="date"
              class="!mb-0 !h-8 !py-0 w-36"
            />
            {{ $t('PAINEL.TO') }}
            <input v-model="toDate" type="date" class="!mb-0 !h-8 !py-0 w-36" />
            <Button :label="$t('PAINEL.APPLY')" sm @click="loadCustom" />
          </div>
        </div>
      </header>

      <div
        class="grid gap-4 sm:grid-cols-2 xl:grid-cols-4"
        data-tour="painel-kpis"
      >
        <KpiCard
          v-for="card in volumeCards"
          :key="card.key"
          :label="$t(`PAINEL.KPI.${card.key.toUpperCase()}`)"
          :icon="card.icon"
          :value="card.value"
          :current="summary[card.key]"
          :previous="previous[card.key]"
        />
      </div>

      <div class="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <KpiCard
          v-for="card in timeCards"
          :key="card.key"
          :label="$t(`PAINEL.KPI.${card.key.toUpperCase()}`)"
          :hint="$t(`PAINEL.KPI_HINT.${card.key.toUpperCase()}`)"
          :icon="card.icon"
          :value="humanDuration(summary[card.key])"
          :current="summary[card.key]"
          :previous="previous[card.key]"
          lower-is-better
        />
        <KpiCard
          :label="$t('PAINEL.KPI.RESOLVED')"
          :hint="
            summary.csat
              ? $t('PAINEL.KPI_HINT.CSAT', { rating: summary.csat })
              : ''
          "
          icon="i-lucide-circle-check"
          :value="formatNumber(summary.resolved)"
          :current="summary.resolved"
          :previous="previous.resolved"
        />
      </div>

      <div class="grid gap-4 lg:grid-cols-3">
        <DonutChart :title="$t('PAINEL.BY_TEAM')" :items="teamItems" />
        <DonutChart :title="$t('PAINEL.BY_STATUS')" :items="statusItems" />
        <DonutChart :title="$t('PAINEL.BY_INBOX')" :items="inboxItems" />
      </div>

      <div
        class="flex flex-col gap-4 p-5 rounded-xl bg-n-solid-1 outline outline-1 -outline-offset-1 outline-n-weak"
      >
        <h3 class="text-heading-3 text-n-slate-12">
          {{ $t('PAINEL.TIMELINE') }}
        </h3>
        <BarChart
          v-if="timelineData.categories.length"
          :data="timelineData"
          :aria-label="$t('PAINEL.TIMELINE')"
          :height="280"
        />
      </div>

      <AiHumanCard v-if="aiHuman" :ai-human="aiHuman" />

      <div
        v-if="agents.length"
        class="flex flex-col gap-4 p-5 rounded-xl bg-n-solid-1 outline outline-1 -outline-offset-1 outline-n-weak overflow-x-auto"
      >
        <h3 class="text-heading-3 text-n-slate-12">
          {{ $t('PAINEL.AGENTS.TITLE') }}
        </h3>
        <table class="w-full text-sm min-w-[48rem]">
          <thead>
            <tr class="text-start text-label-small text-n-slate-11">
              <th class="py-2 text-start">{{ $t('PAINEL.AGENTS.AGENT') }}</th>
              <th class="py-2 text-end">{{ $t('PAINEL.AGENTS.OPEN_NOW') }}</th>
              <th class="py-2 text-end">{{ $t('PAINEL.AGENTS.ASSIGNED') }}</th>
              <th class="py-2 text-end">{{ $t('PAINEL.AGENTS.RESOLVED') }}</th>
              <th class="py-2 text-end">{{ $t('PAINEL.AGENTS.CSAT') }}</th>
              <th class="py-2 text-end">
                {{ $t('PAINEL.AGENTS.FIRST_RESPONSE') }}
              </th>
              <th class="py-2 text-end">
                {{ $t('PAINEL.AGENTS.RESOLUTION') }}
              </th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="agent in agents"
              :key="agent.id"
              class="border-t border-n-weak text-n-slate-12"
            >
              <td class="py-2">
                <div class="flex items-center gap-2 min-w-0">
                  <Avatar
                    :name="agent.name"
                    :src="agent.thumbnail"
                    :size="28"
                    rounded-full
                  />
                  <div class="flex flex-col min-w-0">
                    <span class="truncate">{{ agent.name }}</span>
                    <span class="truncate text-xs text-n-slate-11">{{
                      agent.email
                    }}</span>
                  </div>
                </div>
              </td>
              <td class="py-2 text-end tabular-nums">
                {{ agent.open_now || 0 }}
              </td>
              <td class="py-2 text-end tabular-nums">
                {{ agent.assigned || 0 }}
              </td>
              <td class="py-2 text-end tabular-nums">
                {{ agent.resolved || 0 }}
              </td>
              <td class="py-2 text-end tabular-nums">
                {{ agent.csat ?? '—' }}
              </td>
              <td class="py-2 text-end tabular-nums">
                {{ humanDuration(agent.first_response_seconds) }}
              </td>
              <td class="py-2 text-end tabular-nums">
                {{ humanDuration(agent.resolution_seconds) }}
              </td>
            </tr>
          </tbody>
          <tfoot>
            <tr class="border-t border-n-strong font-semibold text-n-slate-12">
              <td class="py-2">{{ $t('PAINEL.AGENTS.TOTAL') }}</td>
              <td class="py-2 text-end tabular-nums">
                {{ agentTotals.open_now }}
              </td>
              <td class="py-2 text-end tabular-nums">
                {{ agentTotals.assigned }}
              </td>
              <td class="py-2 text-end tabular-nums">
                {{ agentTotals.resolved }}
              </td>
              <td class="py-2 text-end tabular-nums">
                {{ summary.csat ?? '—' }}
              </td>
              <td class="py-2 text-end tabular-nums">
                {{ humanDuration(summary.first_response_seconds) }}
              </td>
              <td class="py-2 text-end tabular-nums">
                {{ humanDuration(summary.resolution_seconds) }}
              </td>
            </tr>
          </tfoot>
        </table>
      </div>
    </div>
  </section>
</template>
