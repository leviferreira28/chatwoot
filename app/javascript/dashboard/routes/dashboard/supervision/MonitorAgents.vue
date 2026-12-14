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
const expandedIds = ref(new Set());

const teamName = id => props.teams.find(team => team.id === id)?.name || '';

const VIEW_MODES = Object.freeze({ TEAM: 'team', ALL: 'all' });
const viewMode = ref(VIEW_MODES.TEAM);

const sections = computed(() =>
  viewMode.value === VIEW_MODES.TEAM
    ? groupCardsByTeam(props.cards, props.teams)
    : [{ key: 'all', team: null, cards: props.cards }]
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

const isExpanded = id => expandedIds.value.has(id);

const toggle = id => {
  const next = new Set(expandedIds.value);
  if (next.has(id)) next.delete(id);
  else next.add(id);
  expandedIds.value = next;
};

const expandAll = () => {
  expandedIds.value = new Set(props.cards.map(card => card.id));
};

const collapseAll = () => {
  expandedIds.value = new Set();
};

// Last activity as "HH:mm", or "dd/MM HH:mm" when it was not today
const lastActivityLabel = timestamp => {
  const date = fromUnixTime(timestamp);
  return format(date, isToday(date) ? 'HH:mm' : 'dd/MM HH:mm');
};
</script>

<template>
  <div class="flex flex-col flex-1 min-h-0">
    <div class="flex items-center justify-end gap-2 px-4 py-2">
      <div class="flex gap-1 p-0.5 me-auto rounded-lg bg-n-alpha-2">
        <button
          v-for="mode in [VIEW_MODES.TEAM, VIEW_MODES.ALL]"
          :key="mode"
          type="button"
          class="px-2.5 py-0.5 rounded-md text-label-small"
          :class="
            viewMode === mode
              ? 'bg-n-surface-1 text-n-slate-12 shadow-sm'
              : 'text-n-slate-11 hover:text-n-slate-12'
          "
          @click="viewMode = mode"
        >
          {{
            mode === VIEW_MODES.TEAM
              ? $t('SUPERVISION.AGENTS.BY_TEAM')
              : $t('SUPERVISION.AGENTS.ALL')
          }}
        </button>
      </div>
      <Button
        :label="$t('SUPERVISION.AGENTS.EXPAND_ALL')"
        icon="i-lucide-chevrons-up-down"
        slate
        ghost
        xs
        @click="expandAll"
      />
      <Button
        :label="$t('SUPERVISION.AGENTS.COLLAPSE_ALL')"
        icon="i-lucide-chevrons-down-up"
        slate
        ghost
        xs
        @click="collapseAll"
      />
    </div>

    <p
      v-if="!cards.length"
      class="m-auto p-6 text-body-main text-n-slate-11 text-center"
    >
      {{ $t('SUPERVISION.AGENTS.EMPTY') }}
    </p>

    <div v-else class="flex flex-col gap-4 px-4 pb-4 overflow-y-auto min-h-0">
      <section
        v-for="section in sections"
        :key="section.key"
        class="flex flex-col gap-2"
      >
        <header
          v-if="viewMode === VIEW_MODES.TEAM"
          class="flex flex-wrap items-baseline gap-x-3 gap-y-1"
        >
          <h3 class="text-heading-3 text-n-slate-12">
            {{ section.team?.name || $t('SUPERVISION.AGENTS.NO_TEAM') }}
          </h3>
          <span class="text-label-small text-n-slate-11">
            {{ sectionSummary(section) }}
          </span>
        </header>
        <div
          class="grid content-start gap-3 grid-cols-1 lg:grid-cols-2 2xl:grid-cols-3"
        >
          <article
            v-for="card in section.cards"
            :key="`${section.key}-${card.id}`"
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
                  <span
                    class="text-body-main font-medium text-n-slate-12 truncate"
                  >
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
                  :class="
                    card.pauseExceeded ? 'text-n-ruby-11' : 'text-n-slate-11'
                  "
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
                      :class="
                        card.waiting ? 'text-n-amber-11' : 'text-n-slate-12'
                      "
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
      </section>
    </div>
  </div>
</template>
