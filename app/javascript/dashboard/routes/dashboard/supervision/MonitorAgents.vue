<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import format from 'date-fns/format';
import fromUnixTime from 'date-fns/fromUnixTime';
import isToday from 'date-fns/isToday';
import {
  AGENT_STATES,
  LONG_WAIT_MINUTES,
  formatMinutes,
  formatSeconds,
  groupCardsByTeam,
  minutesSince,
} from 'dashboard/helper/liveMonitor';
import Avatar from 'dashboard/components-next/avatar/Avatar.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import MonitorConversationRow from './MonitorConversationRow.vue';
import { useMapGetter } from 'dashboard/composables/store';

// One collapsed card per agent: state, pause and the day's numbers. A click opens the
// card with the agent's open conversations; the supervisor takes the agent out of the
// pause, transfers or returns all their conversations.
const props = defineProps({
  cards: {
    type: Array,
    required: true,
  },
  now: {
    type: Number,
    required: true,
  },
  busyAction: {
    type: String,
    default: '',
  },
  teams: {
    type: Array,
    default: () => [],
  },
});

const emit = defineEmits([
  'endPause',
  'transferAll',
  'returnAll',
  'transferOne',
  'takeOver',
  'selectConversation',
]);

const STATE_CLASSES = {
  [AGENT_STATES.PAUSED]: 'bg-n-amber-9/10 text-n-amber-11',
  [AGENT_STATES.ONLINE]: 'bg-n-teal-9/10 text-n-teal-11',
  [AGENT_STATES.BUSY]: 'bg-n-ruby-9/10 text-n-ruby-11',
  [AGENT_STATES.OFFLINE]: 'bg-n-alpha-2 text-n-slate-11',
};

const { t } = useI18n();
const currentUserId = useMapGetter('getCurrentUserID');
// One card open at a time: opening another closes the previous
const expandedId = ref(null);

const teamName = id => props.teams.find(team => team.id === id)?.name || '';

const ALL_KEY = 'all';
const activeKey = ref(ALL_KEY);

// "Todos os atendentes" first, then one sub tab per team (and "Sem time" when needed)
const subTabs = computed(() => [
  {
    key: ALL_KEY,
    team: null,
    label: t('SUPERVISION.AGENTS.ALL'),
    cards: props.cards,
  },
  ...groupCardsByTeam(props.cards, props.teams).map(section => ({
    ...section,
    label: section.team?.name || t('SUPERVISION.AGENTS.NO_TEAM'),
  })),
]);

const activeTab = computed(
  () =>
    subTabs.value.find(tab => tab.key === activeKey.value) || subTabs.value[0]
);

// "1 online · 0 em pausa · 2 na fila" for a team section
const sectionSummary = section =>
  t('SUPERVISION.AGENTS.TEAM_SUMMARY', {
    online: section.cards.filter(card => card.state === AGENT_STATES.ONLINE)
      .length,
    paused: section.cards.filter(card => card.state === AGENT_STATES.PAUSED)
      .length,
    waiting: section.team?.waiting || 0,
  });

const stateLabels = computed(() => ({
  [AGENT_STATES.PAUSED]: t('SUPERVISION.STATES.PAUSED'),
  [AGENT_STATES.ONLINE]: t('SUPERVISION.STATES.ONLINE'),
  [AGENT_STATES.BUSY]: t('SUPERVISION.STATES.BUSY'),
  [AGENT_STATES.OFFLINE]: t('SUPERVISION.STATES.OFFLINE'),
}));

const isExpanded = id => expandedId.value === id;

const toggle = id => {
  expandedId.value = isExpanded(id) ? null : id;
};

const selectSubTab = key => {
  activeKey.value = key;
  expandedId.value = null;
};

// Last activity as "HH:mm", or "dd/MM HH:mm" when it was not today
const lastActivityLabel = timestamp => {
  const date = fromUnixTime(timestamp);
  return format(date, isToday(date) ? 'HH:mm' : 'dd/MM HH:mm');
};
</script>

<template>
  <div class="flex flex-col flex-1 min-h-0">
    <div
      class="flex items-center gap-1 px-4 py-2 overflow-x-auto border-b border-n-weak"
    >
      <button
        v-for="tab in subTabs"
        :key="tab.key"
        type="button"
        class="flex flex-shrink-0 items-center gap-1.5 px-3 py-1 rounded-full text-label-small"
        :class="
          activeTab.key === tab.key
            ? 'bg-n-brand/10 text-n-brand'
            : 'text-n-slate-11 hover:bg-n-alpha-2 hover:text-n-slate-12'
        "
        @click="selectSubTab(tab.key)"
      >
        {{ tab.label }}
        <span
          class="px-1.5 rounded-full bg-n-alpha-2 text-n-slate-11 tabular-nums"
        >
          {{ tab.cards.length }}
        </span>
      </button>
    </div>
    <p
      v-if="activeTab.team"
      class="mb-0 px-4 pt-2 text-label-small text-n-slate-11"
    >
      {{ sectionSummary(activeTab) }}
    </p>

    <p
      v-if="!cards.length"
      class="m-auto p-6 text-body-main text-n-slate-11 text-center"
    >
      {{ $t('SUPERVISION.AGENTS.EMPTY') }}
    </p>

    <div
      v-else
      class="grid content-start gap-3 p-4 overflow-y-auto min-h-0 grid-cols-1 lg:grid-cols-2 2xl:grid-cols-3"
    >
      <article
        v-for="card in activeTab.cards"
        :key="card.id"
        class="flex flex-col rounded-xl bg-n-solid-1 outline outline-1 -outline-offset-1"
        :class="card.pauseExceeded ? 'outline-n-ruby-9' : 'outline-n-weak'"
      >
        <button
          type="button"
          class="flex items-start gap-3 p-3 text-start"
          :aria-expanded="isExpanded(card.id)"
          @click="toggle(card.id)"
        >
          <Avatar
            :name="card.name"
            :src="card.thumbnail"
            :size="32"
            rounded-full
          />
          <span class="flex flex-col flex-1 min-w-0 gap-1">
            <span class="flex items-center justify-between gap-2">
              <span class="text-body-main font-medium text-n-slate-12 truncate">
                {{ card.name }}
              </span>
              <span
                class="flex-shrink-0 px-1.5 py-0.5 rounded text-label-small"
                :class="STATE_CLASSES[card.state]"
              >
                {{ stateLabels[card.state] }}
              </span>
            </span>
            <span
              v-if="card.pause"
              class="text-label-small"
              :class="card.pauseExceeded ? 'text-n-ruby-11' : 'text-n-slate-11'"
            >
              {{
                $t('SUPERVISION.AGENTS.PAUSE_INFO', {
                  reason: card.pause.reason_name,
                  minutes: minutesSince(card.pause.started_at, now),
                })
              }}
              <template v-if="card.pause.max_duration_minutes">
                {{
                  $t('SUPERVISION.AGENTS.PAUSE_LIMIT', {
                    limit: card.pause.max_duration_minutes,
                  })
                }}
              </template>
            </span>
            <span
              class="grid grid-cols-3 gap-x-3 gap-y-1 text-label-small text-n-slate-11"
            >
              <span>
                {{ $t('SUPERVISION.AGENTS.OPEN') }}
                <strong class="text-n-slate-12 tabular-nums">
                  {{ card.open }}
                </strong>
              </span>
              <span>
                {{ $t('SUPERVISION.AGENTS.WAITING') }}
                <strong
                  class="tabular-nums"
                  :class="card.waiting ? 'text-n-amber-11' : 'text-n-slate-12'"
                >
                  {{ card.waiting }}
                </strong>
              </span>
              <span>
                {{ $t('SUPERVISION.AGENTS.LONGEST_WAIT') }}
                <strong
                  class="tabular-nums"
                  :class="
                    card.longestWait >= LONG_WAIT_MINUTES
                      ? 'text-n-ruby-11'
                      : 'text-n-slate-12'
                  "
                >
                  {{
                    card.longestWait
                      ? formatMinutes(card.longestWait)
                      : $t('SUPERVISION.AGENTS.NONE')
                  }}
                </strong>
              </span>
              <span>
                {{ $t('SUPERVISION.AGENTS.RESOLVED_TODAY') }}
                <strong class="text-n-slate-12 tabular-nums">
                  {{ card.resolved_today }}
                </strong>
              </span>
              <span>
                {{ $t('SUPERVISION.AGENTS.FIRST_RESPONSE') }}
                <strong class="text-n-slate-12 tabular-nums">
                  {{ formatSeconds(card.avg_first_response_seconds) }}
                </strong>
              </span>
              <span class="truncate">
                {{ $t('SUPERVISION.AGENTS.LAST_ACTIVITY') }}
                <strong class="text-n-slate-12">
                  {{
                    card.last_activity_at
                      ? lastActivityLabel(card.last_activity_at)
                      : $t('SUPERVISION.AGENTS.NONE')
                  }}
                </strong>
              </span>
            </span>
          </span>
          <span
            class="flex-shrink-0 size-4 mt-1 text-n-slate-11"
            :class="
              isExpanded(card.id)
                ? 'i-lucide-chevron-up'
                : 'i-lucide-chevron-down'
            "
          />
        </button>

        <div
          v-if="isExpanded(card.id)"
          class="flex flex-col gap-2 px-3 pb-3 border-t border-n-weak"
        >
          <div class="flex flex-wrap gap-2 pt-3">
            <Button
              v-if="card.pause"
              :label="$t('SUPERVISION.AGENTS.END_PAUSE')"
              :is-loading="busyAction === `pause-${card.id}`"
              icon="i-lucide-play"
              amber
              faded
              xs
              @click="emit('endPause', card)"
            />
            <Button
              :label="$t('SUPERVISION.AGENTS.TRANSFER_ALL')"
              :disabled="!card.open"
              icon="i-lucide-arrow-right-left"
              slate
              faded
              xs
              @click="emit('transferAll', card)"
            />
            <Button
              :label="$t('SUPERVISION.AGENTS.RETURN_ALL')"
              :disabled="!card.open"
              icon="i-lucide-undo-2"
              slate
              faded
              xs
              @click="emit('returnAll', card)"
            />
          </div>
          <p
            v-if="!card.conversations.length"
            class="mb-0 text-label-small text-n-slate-11"
          >
            {{ $t('SUPERVISION.AGENTS.NO_CONVERSATIONS') }}
          </p>
          <div
            v-if="card.conversations.length"
            class="-mx-3 border-t border-n-weak"
          >
            <MonitorConversationRow
              v-for="conversation in card.conversations"
              :key="conversation.id"
              :conversation="conversation"
              :now="now"
              :subtitle="teamName(conversation.team_id)"
              @select="id => emit('selectConversation', id)"
            >
              <template #actions>
                <Button
                  v-if="card.id !== currentUserId"
                  :label="$t('SUPERVISION.WATCH.TAKE_OVER')"
                  :is-loading="busyAction === `take-${conversation.id}`"
                  icon="i-lucide-user-check"
                  faded
                  xs
                  @click="emit('takeOver', conversation)"
                />
                <Button
                  v-tooltip.top="$t('SUPERVISION.WATCH.TRANSFER')"
                  icon="i-lucide-arrow-right-left"
                  slate
                  ghost
                  xs
                  @click="emit('transferOne', conversation, card)"
                />
              </template>
            </MonitorConversationRow>
          </div>
        </div>
      </article>
    </div>
  </div>
</template>
