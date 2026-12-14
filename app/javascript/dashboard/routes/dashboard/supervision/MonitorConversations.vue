<script setup>
import { computed, toRef } from 'vue';
import { useI18n } from 'vue-i18n';
import { UNASSIGNED, filterConversations } from 'dashboard/helper/liveMonitor';
import Select from 'dashboard/components-next/select/Select.vue';
import MonitorConversationRow from './MonitorConversationRow.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import { useMapGetter } from 'dashboard/composables/store';
import { useMonitorNames } from './useMonitorNames';
import ConversationWatch from './ConversationWatch.vue';

// Open conversations of the supervised teams, longest wait first, filtered by agent,
// team and inbox; picking one opens it read-only beside the list.
const props = defineProps({
  conversations: {
    type: Array,
    required: true,
  },
  agentCards: {
    type: Array,
    required: true,
  },
  teams: {
    type: Array,
    required: true,
  },
  now: {
    type: Number,
    required: true,
  },
  selectedId: {
    type: Number,
    default: null,
  },
  busyAction: {
    type: String,
    default: '',
  },
});

const emit = defineEmits(['select', 'changed', 'transfer', 'takeOver']);

const filters = defineModel('filters', {
  type: Object,
  default: () => ({ agentId: '', teamId: '', inboxId: '' }),
});

const ALL = '';

const { t } = useI18n();
const currentUserId = useMapGetter('getCurrentUserID');
const { inboxName, teamName, agentName } = useMonitorNames({
  agentCards: toRef(props, 'agentCards'),
  teams: toRef(props, 'teams'),
});

const rowSubtitle = conversation =>
  [
    teamName(conversation.team_id) || t('SUPERVISION.CONVERSATIONS.NO_TEAM'),
    agentName(conversation.assignee_id) ||
      t('SUPERVISION.CONVERSATIONS.UNASSIGNED'),
  ].join(' · ');

const agentOptions = computed(() => [
  { value: ALL, label: t('SUPERVISION.CONVERSATIONS.ALL_AGENTS') },
  { value: UNASSIGNED, label: t('SUPERVISION.CONVERSATIONS.UNASSIGNED') },
  ...props.agentCards.map(card => ({ value: card.id, label: card.name })),
]);
const inboxOptions = computed(() => {
  const ids = new Set(props.conversations.map(item => item.inbox_id));
  return [
    { value: ALL, label: t('SUPERVISION.CONVERSATIONS.ALL_INBOXES') },
    ...[...ids].map(id => ({ value: id, label: inboxName(id) || `#${id}` })),
  ];
});
const teamOptions = computed(() => [
  { value: ALL, label: t('SUPERVISION.CONVERSATIONS.ALL_TEAMS') },
  ...props.teams.map(team => ({ value: team.id, label: team.name })),
]);

const visible = computed(() =>
  filterConversations(
    props.conversations,
    {
      agentId: filters.value.agentId || null,
      teamId: filters.value.teamId || null,
      inboxId: filters.value.inboxId || null,
    },
    props.now
  )
);

const selected = computed(() =>
  props.conversations.find(item => item.id === props.selectedId)
);

const updateFilter = (key, value) => {
  filters.value = { ...filters.value, [key]: value };
};
</script>

<template>
  <div class="flex flex-1 min-h-0">
    <div
      class="flex flex-col min-h-0"
      :class="selected ? 'w-96 flex-shrink-0 max-lg:hidden' : 'flex-1'"
    >
      <div
        class="flex flex-wrap items-center gap-2 px-4 py-2 border-b border-n-weak"
      >
        <Select
          :model-value="filters.agentId"
          :options="agentOptions"
          @update:model-value="value => updateFilter('agentId', value)"
        />
        <Select
          :model-value="filters.teamId"
          :options="teamOptions"
          @update:model-value="value => updateFilter('teamId', value)"
        />
        <Select
          :model-value="filters.inboxId"
          :options="inboxOptions"
          @update:model-value="value => updateFilter('inboxId', value)"
        />
      </div>
      <ul class="flex flex-col overflow-y-auto min-h-0 mb-0">
        <li
          v-if="!visible.length"
          class="m-auto p-6 text-body-main text-n-slate-11"
        >
          {{ $t('SUPERVISION.CONVERSATIONS.EMPTY') }}
        </li>
        <li v-for="conversation in visible" :key="conversation.id">
          <MonitorConversationRow
            :conversation="conversation"
            :now="now"
            :selected="conversation.id === selectedId"
            :subtitle="rowSubtitle(conversation)"
            class="px-4"
            @select="id => emit('select', id)"
          >
            <template
              v-if="conversation.assignee_id !== currentUserId"
              #actions
            >
              <Button
                :label="$t('SUPERVISION.WATCH.TAKE_OVER')"
                :is-loading="busyAction === `take-${conversation.id}`"
                icon="i-lucide-user-check"
                faded
                xs
                @click="emit('takeOver', conversation)"
              />
            </template>
          </MonitorConversationRow>
        </li>
      </ul>
    </div>

    <ConversationWatch
      v-if="selected"
      :conversation="selected"
      :inbox-name="inboxName(selected.inbox_id)"
      :team-name="teamName(selected.team_id)"
      :assignee-name="agentName(selected.assignee_id)"
      @changed="emit('changed')"
      @transfer="conversation => emit('transfer', conversation)"
      @close="emit('select', null)"
    />
    <p
      v-else-if="visible.length"
      class="hidden lg:flex flex-1 items-center justify-center p-6 text-body-main text-n-slate-11 border-s border-n-weak"
    >
      {{ $t('SUPERVISION.CONVERSATIONS.SELECT_HINT') }}
    </p>
  </div>
</template>
