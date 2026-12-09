<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useIntervalFn } from '@vueuse/core';
import { useRoute, useRouter } from 'vue-router';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import ConversationAPI from 'dashboard/api/inbox/conversation';
import { useAbortableRequest } from 'dashboard/composables/useAbortableRequest';
import {
  LONG_WAIT_MINUTES,
  UNASSIGNED,
  buildSupervisionFilter,
  summarizeByAgent,
  waitingMinutes,
} from 'dashboard/helper/supervision';
import Select from 'dashboard/components-next/select/Select.vue';
import Avatar from 'dashboard/components-next/avatar/Avatar.vue';
import ConversationWatch from './ConversationWatch.vue';

// Every open conversation of the account, refreshed every few seconds, for supervisors
const LIST_REFRESH_MS = 5000;
const CLOCK_TICK_MS = 30000;
const ALL = '';
// The filter API pages by 25; a few pages cover a supervisor's live queue
const PAGE_SIZE = 25;
const MAX_PAGES = 8;

const { t } = useI18n();
const route = useRoute();
const router = useRouter();
const store = useStore();
const agents = useMapGetter('agents/getAgents');
const inboxes = useMapGetter('inboxes/getInboxes');
const teams = useMapGetter('teams/getTeams');

const conversations = ref([]);
const isLoading = ref(true);
const now = ref(Date.now());
const assigneeId = ref(ALL);
const inboxId = ref(ALL);
const teamId = ref(ALL);
const { run: runRequest } = useAbortableRequest();

const selectedId = computed(() =>
  route.params.conversationId ? Number(route.params.conversationId) : null
);
const selectedConversation = computed(() =>
  conversations.value.find(item => item.id === selectedId.value)
);

const inboxName = id => inboxes.value.find(inbox => inbox.id === id)?.name || '';

const agentOptions = computed(() => [
  { value: ALL, label: t('SUPERVISION.ALL_AGENTS') },
  { value: UNASSIGNED, label: t('SUPERVISION.UNASSIGNED') },
  ...agents.value.map(agent => ({ value: agent.id, label: agent.name })),
]);
const inboxOptions = computed(() => [
  { value: ALL, label: t('SUPERVISION.ALL_INBOXES') },
  ...inboxes.value.map(inbox => ({ value: inbox.id, label: inbox.name })),
]);
const teamOptions = computed(() => [
  { value: ALL, label: t('SUPERVISION.ALL_TEAMS') },
  ...teams.value.map(team => ({ value: team.id, label: team.name })),
]);

const sortedConversations = computed(() =>
  [...conversations.value].sort(
    (first, second) =>
      waitingMinutes(second, now.value) - waitingMinutes(first, now.value)
  )
);

const stats = computed(() => ({
  open: conversations.value.length,
  unassigned: conversations.value.filter(item => !item.meta?.assignee).length,
  longWait: conversations.value.filter(
    item => waitingMinutes(item, now.value) >= LONG_WAIT_MINUTES
  ).length,
}));

const agentSummary = computed(() => summarizeByAgent(conversations.value));

const fetchConversations = async () => {
  try {
    const queryData = buildSupervisionFilter({
      assigneeId: assigneeId.value,
      inboxId: inboxId.value,
      teamId: teamId.value,
    });
    const allPages = await runRequest(async signal => {
      const collected = [];
      for (let page = 1; page <= MAX_PAGES; page += 1) {
        // Pages depend on each other's size, so they load one after another
        // eslint-disable-next-line no-await-in-loop
        const response = await ConversationAPI.filter(
          { queryData, page },
          { signal }
        );
        collected.push(...response.data.payload);
        if (response.data.payload.length < PAGE_SIZE) break;
      }
      return collected;
    });
    // A superseded refresh resolves empty; the newer one fills the list
    if (allPages) conversations.value = allPages;
  } catch (error) {
    // A failed refresh keeps the last list; the next tick retries
  } finally {
    isLoading.value = false;
  }
};

const selectConversation = id => {
  router.push({
    name: 'supervision_index',
    params: { conversationId: id || undefined },
  });
};

const filterByAgent = id => {
  assigneeId.value = assigneeId.value === id ? ALL : id;
};

watch([assigneeId, inboxId, teamId], () => {
  isLoading.value = true;
  fetchConversations();
});

useIntervalFn(fetchConversations, LIST_REFRESH_MS);
useIntervalFn(() => {
  now.value = Date.now();
}, CLOCK_TICK_MS);

onMounted(() => {
  store.dispatch('agents/get');
  store.dispatch('teams/get');
  fetchConversations();
});
</script>

<template>
  <div class="flex flex-col w-full h-full min-h-0 bg-n-surface-1">
    <header class="flex flex-col gap-3 px-6 pt-5 pb-4 border-b border-n-weak">
      <div class="flex flex-wrap items-center justify-between gap-3">
        <div class="flex flex-col">
          <h1 class="text-heading-1 text-n-slate-12">
            {{ $t('SUPERVISION.HEADER') }}
          </h1>
          <p class="text-body-main text-n-slate-11">
            {{ $t('SUPERVISION.DESCRIPTION') }}
          </p>
        </div>
        <div class="flex flex-wrap gap-2">
          <Select v-model="assigneeId" :options="agentOptions" />
          <Select v-model="inboxId" :options="inboxOptions" />
          <Select v-model="teamId" :options="teamOptions" />
        </div>
      </div>
      <div class="flex flex-wrap items-center gap-2">
        <span
          class="px-2.5 py-1 rounded-lg bg-n-alpha-2 text-label-small text-n-slate-12"
        >
          {{ $t('SUPERVISION.OPEN_COUNT', { count: stats.open }) }}
        </span>
        <span
          class="px-2.5 py-1 rounded-lg bg-n-amber-9/10 text-label-small text-n-amber-11"
        >
          {{ $t('SUPERVISION.UNASSIGNED_COUNT', { count: stats.unassigned }) }}
        </span>
        <span
          class="px-2.5 py-1 rounded-lg bg-n-ruby-9/10 text-label-small text-n-ruby-11"
        >
          {{
            $t('SUPERVISION.LONG_WAIT_COUNT', {
              count: stats.longWait,
              minutes: LONG_WAIT_MINUTES,
            })
          }}
        </span>
        <button
          v-for="agent in agentSummary"
          :key="agent.id"
          type="button"
          class="px-2.5 py-1 rounded-lg text-label-small outline outline-1 -outline-offset-1"
          :class="
            assigneeId === agent.id
              ? 'outline-n-brand text-n-brand'
              : 'outline-n-weak text-n-slate-11 hover:text-n-slate-12'
          "
          @click="filterByAgent(agent.id)"
        >
          {{ agent.name }} · {{ agent.count }}
        </button>
      </div>
    </header>

    <div class="flex flex-1 min-h-0">
      <ul
        class="flex flex-col overflow-y-auto min-h-0"
        :class="selectedConversation ? 'w-96 flex-shrink-0' : 'flex-1'"
      >
        <li
          v-if="!isLoading && !sortedConversations.length"
          class="m-auto p-6 text-body-main text-n-slate-11"
        >
          {{ $t('SUPERVISION.EMPTY') }}
        </li>
        <li v-for="conversation in sortedConversations" :key="conversation.id">
          <button
            type="button"
            class="flex items-start gap-3 w-full px-4 py-3 text-start border-b border-n-weak hover:bg-n-alpha-1"
            :class="{ 'bg-n-alpha-2': conversation.id === selectedId }"
            @click="selectConversation(conversation.id)"
          >
            <Avatar
              :name="conversation.meta?.sender?.name"
              :src="conversation.meta?.sender?.thumbnail"
              :size="32"
              rounded-full
            />
            <span class="flex flex-col flex-1 min-w-0 gap-0.5">
              <span class="flex items-center justify-between gap-2">
                <span class="text-body-main text-n-slate-12 truncate">
                  {{ conversation.meta?.sender?.name }}
                </span>
                <span
                  v-if="waitingMinutes(conversation, now)"
                  class="flex-shrink-0 text-label-small tabular-nums"
                  :class="
                    waitingMinutes(conversation, now) >= LONG_WAIT_MINUTES
                      ? 'text-n-ruby-11'
                      : 'text-n-slate-11'
                  "
                >
                  {{
                    $t('SUPERVISION.WAITING', {
                      minutes: waitingMinutes(conversation, now),
                    })
                  }}
                </span>
              </span>
              <span class="text-label-small text-n-slate-11 truncate">
                {{ inboxName(conversation.inbox_id) }}
                <template v-if="conversation.meta?.team">
                  · {{ conversation.meta.team.name }}
                </template>
                ·
                {{
                  conversation.meta?.assignee
                    ? conversation.meta.assignee.available_name ||
                      conversation.meta.assignee.name
                    : $t('SUPERVISION.UNASSIGNED')
                }}
              </span>
              <span class="text-label-small text-n-slate-10 truncate">
                {{ conversation.last_non_activity_message?.content }}
              </span>
            </span>
          </button>
        </li>
      </ul>

      <ConversationWatch
        v-if="selectedConversation"
        :conversation="selectedConversation"
        :inbox-name="inboxName(selectedConversation.inbox_id)"
        @assigned="fetchConversations"
        @close="selectConversation(null)"
      />
    </div>
  </div>
</template>
