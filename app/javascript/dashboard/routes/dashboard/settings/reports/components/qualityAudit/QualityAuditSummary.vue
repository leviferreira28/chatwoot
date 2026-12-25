<script setup>
import { computed } from 'vue';
import {
  CLASS_BAR,
  CLASS_TEXT,
  classOf,
  distributionParts,
  scoreText,
} from 'dashboard/helper/qualityAudit';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';

// A month's figures: the cards, the classes, the teams, the attendants' ranking (click to see
// their conversations), how each criterion went and the critical cases (click to open)
const props = defineProps({
  run: { type: Object, required: true },
});
const emit = defineEmits(['selectAgent', 'openItem']);

const summary = computed(() => props.run.summary);
const parts = computed(() => distributionParts(summary.value.distribution));
const cards = computed(() => [
  {
    key: 'average',
    value: summary.value.average ?? '—',
    class: scoreText(summary.value.average),
  },
  { key: 'audited', value: summary.value.audited, class: 'text-n-slate-12' },
  {
    key: 'agents',
    value: summary.value.ranking.length,
    class: 'text-n-slate-12',
  },
  {
    key: 'criticals',
    value: summary.value.criticals.length,
    class: summary.value.criticals.length
      ? 'text-n-ruby-11'
      : 'text-n-slate-12',
  },
]);
const rateText = rate => (rate === null ? 'text-n-slate-10' : scoreText(rate));
const rateBar = rate => CLASS_BAR[classOf(rate)] || 'bg-n-slate-6';
</script>

<template>
  <div class="flex flex-col gap-6">
    <section class="grid grid-cols-2 gap-3 lg:grid-cols-4">
      <div
        v-for="card in cards"
        :key="card.key"
        class="flex flex-col gap-1 p-4 rounded-xl bg-n-solid-2 outline outline-1 -outline-offset-1 outline-n-weak"
      >
        <span class="flex items-center gap-1 text-label-small text-n-slate-11">
          {{ $t(`QUALITY_AUDIT.CARDS.${card.key.toUpperCase()}`) }}
          <HelpTip
            :text="$t(`QUALITY_AUDIT.CARDS.${card.key.toUpperCase()}_HELP`)"
          />
        </span>
        <span class="text-heading-1 tabular-nums" :class="card.class">
          {{ card.value }}
        </span>
      </div>
    </section>

    <section class="flex flex-col gap-2">
      <h2 class="text-heading-2 text-n-slate-12">
        {{ $t('QUALITY_AUDIT.DISTRIBUTION') }}
      </h2>
      <div class="flex h-3 overflow-hidden rounded-full bg-n-slate-4">
        <div
          v-for="part in parts"
          :key="part.name"
          :class="CLASS_BAR[part.name]"
          :style="{ width: `${part.percent}%` }"
        />
      </div>
      <div class="flex flex-wrap gap-4 text-label-small text-n-slate-11">
        <span
          v-for="part in parts"
          :key="part.name"
          :class="CLASS_TEXT[part.name]"
        >
          {{ $t(`QUALITY_AUDIT.CLASSES.${part.name}`) }}: {{ part.count }} ({{
            part.percent
          }}%)
        </span>
      </div>
    </section>

    <section class="grid grid-cols-1 gap-6 xl:grid-cols-2">
      <div class="flex flex-col gap-2">
        <h2 class="text-heading-2 text-n-slate-12">
          {{ $t('QUALITY_AUDIT.TEAMS') }}
        </h2>
        <table class="w-full text-body-main">
          <thead>
            <tr class="text-label-small text-n-slate-11 text-start">
              <th class="py-1 text-start">
                {{ $t('QUALITY_AUDIT.TABLE.TEAM') }}
              </th>
              <th class="py-1 text-end">
                {{ $t('QUALITY_AUDIT.TABLE.SCORE') }}
              </th>
              <th class="py-1 text-end">
                {{ $t('QUALITY_AUDIT.TABLE.AUDITED') }}
              </th>
              <th class="py-1 text-end">
                {{ $t('QUALITY_AUDIT.TABLE.CRITICALS') }}
              </th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="team in summary.teams"
              :key="team.team_id || 'none'"
              class="border-t border-n-weak"
            >
              <td class="py-2">
                {{ team.name || $t('QUALITY_AUDIT.NO_TEAM') }}
              </td>
              <td
                class="py-2 text-end font-medium tabular-nums"
                :class="scoreText(team.average)"
              >
                {{ team.average }}
              </td>
              <td class="py-2 text-end tabular-nums">{{ team.audited }}</td>
              <td
                class="py-2 text-end tabular-nums"
                :class="team.criticals ? 'text-n-ruby-11' : ''"
              >
                {{ team.criticals }}
              </td>
            </tr>
          </tbody>
        </table>
      </div>
      <div class="flex flex-col gap-2">
        <h2 class="flex items-center gap-1 text-heading-2 text-n-slate-12">
          {{ $t('QUALITY_AUDIT.RANKING') }}
          <HelpTip :text="$t('QUALITY_AUDIT.RANKING_HELP')" />
        </h2>
        <table class="w-full text-body-main">
          <thead>
            <tr class="text-label-small text-n-slate-11">
              <th class="py-1 text-start">
                {{ $t('QUALITY_AUDIT.TABLE.AGENT') }}
              </th>
              <th class="py-1 text-end">
                {{ $t('QUALITY_AUDIT.TABLE.SCORE') }}
              </th>
              <th class="py-1 text-end">
                {{ $t('QUALITY_AUDIT.TABLE.AUDITED') }}
              </th>
              <th class="py-1 text-end">
                {{ $t('QUALITY_AUDIT.TABLE.CRITICALS') }}
              </th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="agent in summary.ranking"
              :key="agent.user_id"
              class="border-t border-n-weak cursor-pointer hover:bg-n-alpha-1"
              @click="emit('selectAgent', agent.user_id)"
            >
              <td class="py-2">{{ agent.name }}</td>
              <td
                class="py-2 text-end font-medium tabular-nums"
                :class="scoreText(agent.average)"
              >
                {{ agent.average }}
              </td>
              <td class="py-2 text-end tabular-nums">
                {{ agent.audited }} / {{ agent.total_in_period }}
              </td>
              <td
                class="py-2 text-end tabular-nums"
                :class="agent.criticals ? 'text-n-ruby-11' : ''"
              >
                {{ agent.criticals }}
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </section>

    <section class="flex flex-col gap-2">
      <h2 class="flex items-center gap-1 text-heading-2 text-n-slate-12">
        {{ $t('QUALITY_AUDIT.CRITERIA') }}
        <HelpTip :text="$t('QUALITY_AUDIT.CRITERIA_HELP')" />
      </h2>
      <div
        v-for="criterion in summary.criteria"
        :key="criterion.name"
        class="grid items-center grid-cols-[minmax(0,14rem)_1fr_4rem_6rem] gap-3 text-body-main"
      >
        <span class="truncate">{{ criterion.name }}</span>
        <div class="h-2 overflow-hidden rounded-full bg-n-slate-4">
          <div
            class="h-full"
            :class="rateBar(criterion.rate)"
            :style="{ width: `${criterion.rate || 0}%` }"
          />
        </div>
        <span
          class="text-end font-medium tabular-nums"
          :class="rateText(criterion.rate)"
        >
          {{ criterion.rate === null ? '—' : `${criterion.rate}%` }}
        </span>
        <span class="text-end text-label-small text-n-slate-11 tabular-nums">
          {{
            $t('QUALITY_AUDIT.FLAGGED', {
              count: criterion.parcial + criterion.nao_conforme,
              total:
                criterion.conforme + criterion.parcial + criterion.nao_conforme,
            })
          }}
        </span>
      </div>
    </section>

    <section v-if="summary.criticals.length" class="flex flex-col gap-2">
      <h2 class="text-heading-2 text-n-slate-12">
        {{ $t('QUALITY_AUDIT.CRITICALS') }}
      </h2>
      <button
        v-for="critical in summary.criticals"
        :key="critical.id"
        type="button"
        class="flex flex-col items-start gap-0.5 px-3 py-2 text-start rounded-lg bg-n-ruby-2 hover:bg-n-ruby-3"
        @click="emit('openItem', critical.id)"
      >
        <span class="font-medium text-n-ruby-11">
          #{{ critical.conversation_id }} · {{ critical.agent }} ·
          {{ critical.score }} ·
          {{
            critical.critical
              ? $t('QUALITY_AUDIT.CRITICAL_FAILURE')
              : $t('QUALITY_AUDIT.CRITICAL_SCORE')
          }}
        </span>
        <span class="text-label-small text-n-slate-11 line-clamp-2">{{
          critical.reason
        }}</span>
      </button>
    </section>
  </div>
</template>
