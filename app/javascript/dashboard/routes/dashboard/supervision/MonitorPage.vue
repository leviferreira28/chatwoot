<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useEventListener, useIntervalFn } from '@vueuse/core';
import { useRoute, useRouter } from 'vue-router';
import format from 'date-fns/format';
import { useAlert } from 'dashboard/composables';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { useAdmin } from 'dashboard/composables/useAdmin';
import LiveMonitorAPI from 'dashboard/api/liveMonitor';
import {
  LONG_WAIT_MINUTES,
  buildAgentCards,
  buildAlerts,
  buildQueueCards,
  summarize,
} from 'dashboard/helper/liveMonitor';
import MonitorAgents from './MonitorAgents.vue';
import MonitorQueues from './MonitorQueues.vue';
import MonitorConversations from './MonitorConversations.vue';
import TransferDialog from './TransferDialog.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import ConversationWatch from './ConversationWatch.vue';
import { useMonitorNames } from './useMonitorNames';

// Live monitor ("Monitoramento"): administrators follow the whole account, team supervisors
// their teams. Numbers and red alerts on top; agents, queues and conversations in tabs.
const REFRESH_MS = 10000;
const CLOCK_TICK_MS = 30000;
// Moves run on the server right away; the queue's distribution follows in the background
const AFTER_MOVE_REFRESH_MS = 1500;
const HTTP_FORBIDDEN = 403;
const TABS = Object.freeze({
  AGENTS: 'agents',
  QUEUES: 'queues',
  CONVERSATIONS: 'conversations',
});

const { t } = useI18n();
const route = useRoute();
const router = useRouter();
const store = useStore();
const { isAdmin } = useAdmin();
const currentUserId = useMapGetter('getCurrentUserID');

const overview = ref(null);
const isForbidden = ref(false);
const hasLoadError = ref(false);
const now = ref(Date.now());
const updatedAt = ref(null);
const activeTab = ref(
  route.params.conversationId ? TABS.CONVERSATIONS : TABS.AGENTS
);
const busyAction = ref('');
const conversationFilters = ref({ agentId: '', teamId: '', inboxId: '' });
const transferDialogRef = ref(null);

const conversations = computed(() => overview.value?.conversations || []);
const agentCards = computed(() =>
  buildAgentCards({
    agents: overview.value?.agents || [],
    conversations: conversations.value,
    nowMs: now.value,
  })
);
const queueCards = computed(() =>
  buildQueueCards({
    teams: overview.value?.teams || [],
    agents: overview.value?.agents || [],
    nowMs: now.value,
  })
);
const summary = computed(() =>
  summarize({
    conversations: conversations.value,
    agentCards: agentCards.value,
    nowMs: now.value,
  })
);
const alerts = computed(() =>
  buildAlerts({
    agentCards: agentCards.value,
    queueCards: queueCards.value,
    summary: summary.value,
  })
);

const selectedId = computed(() =>
  route.params.conversationId ? Number(route.params.conversationId) : null
);

const tabLabels = computed(() => ({
  [TABS.AGENTS]: t('SUPERVISION.TABS.AGENTS'),
  [TABS.QUEUES]: t('SUPERVISION.TABS.QUEUES'),
  [TABS.CONVERSATIONS]: t('SUPERVISION.TABS.CONVERSATIONS'),
}));

const tabHelp = computed(() => ({
  [TABS.AGENTS]: t('SUPERVISION.HELP.AGENTS'),
  [TABS.QUEUES]: t('SUPERVISION.HELP.QUEUES'),
  [TABS.CONVERSATIONS]: t('SUPERVISION.HELP.CONVERSATIONS'),
}));

const metrics = computed(() => [
  {
    key: 'open',
    value: summary.value.open,
    label: t('SUPERVISION.METRICS.OPEN'),
  },
  {
    key: 'queue',
    value: summary.value.inQueue,
    label: t('SUPERVISION.METRICS.IN_QUEUE'),
    tone: summary.value.inQueue ? 'amber' : '',
  },
  {
    key: 'wait',
    value: summary.value.longWaits,
    label: t('SUPERVISION.METRICS.LONG_WAITS', { minutes: LONG_WAIT_MINUTES }),
    tone: summary.value.longWaits ? 'ruby' : '',
  },
  {
    key: 'bot',
    value: overview.value?.automation_count || 0,
    label: t('SUPERVISION.METRICS.AUTOMATION'),
  },
  {
    key: 'online',
    value: summary.value.online,
    label: t('SUPERVISION.METRICS.ONLINE'),
    tone: 'teal',
  },
  {
    key: 'paused',
    value: summary.value.paused,
    label: t('SUPERVISION.METRICS.PAUSED'),
    tone: summary.value.paused ? 'amber' : '',
  },
  {
    key: 'busy',
    value: summary.value.busy,
    label: t('SUPERVISION.METRICS.BUSY'),
  },
  {
    key: 'offline',
    value: summary.value.offline,
    label: t('SUPERVISION.METRICS.OFFLINE'),
  },
]);

const TONE_CLASSES = {
  amber: 'text-n-amber-11',
  ruby: 'text-n-ruby-11',
  teal: 'text-n-teal-11',
};

const alertText = alert => {
  if (alert.kind === 'pause') {
    return t('SUPERVISION.ALERTS.PAUSE', { name: alert.name });
  }
  if (alert.kind === 'queue') {
    return t('SUPERVISION.ALERTS.QUEUE', {
      name: alert.name,
      count: alert.count,
    });
  }
  return t('SUPERVISION.ALERTS.WAIT', {
    count: alert.count,
    minutes: LONG_WAIT_MINUTES,
  });
};

const load = async () => {
  try {
    const timezone = Intl.DateTimeFormat().resolvedOptions().timeZone;
    const response = await LiveMonitorAPI.overview(timezone);
    overview.value = response.data;
    updatedAt.value = new Date();
    hasLoadError.value = false;
  } catch (error) {
    if (error.response?.status === HTTP_FORBIDDEN) {
      isForbidden.value = true;
      return;
    }
    hasLoadError.value = true;
  }
};

const refreshSoon = () => {
  setTimeout(load, AFTER_MOVE_REFRESH_MS);
};

// From the agent cards a conversation opens in a small window over the monitor
const watchedId = ref(null);
const watched = computed(() =>
  conversations.value.find(item => item.id === watchedId.value)
);
const { inboxName, teamName, agentName } = useMonitorNames({
  agentCards,
  teams: computed(() => overview.value?.teams || []),
});

const openWatch = id => {
  watchedId.value = id;
};

const closeWatch = () => {
  watchedId.value = null;
};

useEventListener(document, 'keydown', event => {
  if (event.key === 'Escape' && watchedId.value) closeWatch();
});

const selectConversation = id => {
  if (id) activeTab.value = TABS.CONVERSATIONS;
  router.push({
    name: 'supervision_index',
    params: { conversationId: id || undefined },
  });
};

const runAction = async (key, action, successMessage, errorMessage) => {
  busyAction.value = key;
  try {
    await action();
    useAlert(successMessage);
    refreshSoon();
  } catch (error) {
    useAlert(errorMessage);
  } finally {
    busyAction.value = '';
  }
};

const endPause = card =>
  runAction(
    `pause-${card.id}`,
    () => LiveMonitorAPI.endPause(card.id),
    t('SUPERVISION.AGENTS.PAUSE_ENDED', { name: card.name }),
    t('SUPERVISION.AGENTS.PAUSE_END_ERROR')
  );

const distribute = queue =>
  runAction(
    `distribute-${queue.id}`,
    () => LiveMonitorAPI.distribute(queue.id),
    t('SUPERVISION.QUEUES.DISTRIBUTED', { name: queue.name }),
    t('SUPERVISION.QUEUES.DISTRIBUTE_ERROR')
  );

// The supervisor takes the conversation for themselves
const takeOver = conversation =>
  runAction(
    `take-${conversation.id}`,
    () =>
      LiveMonitorAPI.transfer({
        conversationIds: [conversation.id],
        target: 'agent',
        agentId: currentUserId.value,
      }),
    t('SUPERVISION.WATCH.TAKEN'),
    t('SUPERVISION.WATCH.ERROR')
  );

const openTransfer = (picked, fromAgentId = null, startOn = 'agent') => {
  transferDialogRef.value.open({
    ids: picked.map(item => item.id),
    sourceInboxIds: picked.map(item => item.inbox_id),
    fromAgentId,
    startOn,
  });
};

const transferAll = card => openTransfer(card.conversations, card.id);

const returnAll = card => openTransfer(card.conversations, card.id, 'queue');

const transferOne = (conversation, card = null) =>
  openTransfer([conversation], card?.id || conversation.assignee_id);

const viewQueue = queue => {
  conversationFilters.value = { agentId: '', teamId: queue.id, inboxId: '' };
  activeTab.value = TABS.CONVERSATIONS;
};

useIntervalFn(load, REFRESH_MS);
useIntervalFn(() => {
  now.value = Date.now();
}, CLOCK_TICK_MS);

onMounted(() => {
  store.dispatch('agents/get');
  store.dispatch('teams/get');
  load();
});
</script>

<template>
  <div
    class="flex flex-col flex-1 w-full min-w-0 h-full min-h-0 overflow-hidden bg-n-surface-1"
  >
    <header class="flex flex-col gap-3 px-6 pt-5 pb-4 border-b border-n-weak">
      <div class="flex flex-wrap items-center justify-between gap-3">
        <div class="flex flex-col">
          <h1 class="flex items-center gap-2 text-heading-1 text-n-slate-12">
            {{ $t('SUPERVISION.HEADER') }}
            <HelpTip
              :title="$t('SUPERVISION.HELP.GENERAL_TITLE')"
              :text="$t('SUPERVISION.HELP.GENERAL')"
            />
          </h1>
          <p class="mb-0 text-body-main text-n-slate-11">
            {{
              isAdmin
                ? $t('SUPERVISION.DESCRIPTION_ADMIN')
                : $t('SUPERVISION.DESCRIPTION')
            }}
            <template v-if="updatedAt">
              ·
              {{
                $t('SUPERVISION.UPDATED_AT', {
                  time: format(updatedAt, 'HH:mm:ss'),
                })
              }}
            </template>
          </p>
        </div>
        <div v-if="!isForbidden" class="flex items-center gap-2">
          <HelpTip :title="tabLabels[activeTab]" :text="tabHelp[activeTab]" />
          <div class="flex gap-1 p-0.5 rounded-lg bg-n-alpha-2">
            <button
              v-for="tab in Object.values(TABS)"
              :key="tab"
              type="button"
              class="px-3 py-1 rounded-md text-label-small"
              :class="
                activeTab === tab
                  ? 'bg-n-surface-1 text-n-slate-12 shadow-sm'
                  : 'text-n-slate-11 hover:text-n-slate-12'
              "
              @click="activeTab = tab"
            >
              {{ tabLabels[tab] }}
            </button>
          </div>
        </div>
      </div>

      <template v-if="overview">
        <div class="grid gap-2 grid-cols-2 sm:grid-cols-4 xl:grid-cols-8">
          <div
            v-for="metric in metrics"
            :key="metric.key"
            class="flex flex-col px-3 py-2 rounded-lg bg-n-alpha-1"
          >
            <span class="text-label-small text-n-slate-11 truncate">
              {{ metric.label }}
            </span>
            <span
              class="text-heading-2 tabular-nums"
              :class="TONE_CLASSES[metric.tone] || 'text-n-slate-12'"
            >
              {{ metric.value }}
            </span>
          </div>
        </div>
        <ul v-if="alerts.length" class="flex flex-wrap gap-2 mb-0">
          <li
            v-for="alert in alerts"
            :key="alert.key"
            class="flex items-center gap-1.5 px-2.5 py-1 rounded-lg bg-n-ruby-9 text-white text-label-small"
          >
            <span class="i-lucide-triangle-alert size-3.5" />
            {{ alertText(alert) }}
          </li>
        </ul>
        <p
          v-if="overview.truncated"
          class="mb-0 text-label-small text-n-amber-11"
        >
          {{ $t('SUPERVISION.TRUNCATED') }}
        </p>
      </template>
      <p v-if="hasLoadError" class="mb-0 text-label-small text-n-ruby-11">
        {{ $t('SUPERVISION.LOAD_ERROR') }}
      </p>
    </header>

    <p
      v-if="isForbidden"
      class="m-auto max-w-md p-6 text-body-main text-n-slate-11 text-center"
    >
      {{ $t('SUPERVISION.FORBIDDEN') }}
    </p>
    <template v-else-if="overview">
      <MonitorAgents
        v-if="activeTab === TABS.AGENTS"
        :cards="agentCards"
        :now="now"
        :busy-action="busyAction"
        :teams="overview.teams"
        @end-pause="endPause"
        @transfer-all="transferAll"
        @return-all="returnAll"
        @transfer-one="transferOne"
        @take-over="takeOver"
        @select-conversation="openWatch"
      />
      <MonitorQueues
        v-else-if="activeTab === TABS.QUEUES"
        :queues="queueCards"
        :busy-action="busyAction"
        @distribute="distribute"
        @view-conversations="viewQueue"
      />
      <MonitorConversations
        v-else
        v-model:filters="conversationFilters"
        :conversations="conversations"
        :agent-cards="agentCards"
        :teams="overview.teams"
        :now="now"
        :selected-id="selectedId"
        :busy-action="busyAction"
        @select="selectConversation"
        @changed="refreshSoon"
        @transfer="conversation => transferOne(conversation)"
        @take-over="takeOver"
      />
    </template>

    <div
      v-if="watched"
      class="fixed inset-0 z-50 flex items-center justify-center p-4 bg-n-alpha-black1 backdrop-blur-[1px] max-md:p-0"
      @click.self="closeWatch"
    >
      <div
        class="flex w-full max-w-2xl h-[80vh] overflow-hidden rounded-xl bg-n-surface-1 shadow-xl outline outline-1 outline-n-weak max-md:h-full max-md:max-w-none max-md:rounded-none"
      >
        <ConversationWatch
          :conversation="watched"
          :inbox-name="inboxName(watched.inbox_id)"
          :team-name="teamName(watched.team_id)"
          :assignee-name="agentName(watched.assignee_id)"
          class="!border-s-0"
          @changed="refreshSoon"
          @transfer="conversation => transferOne(conversation)"
          @close="closeWatch"
        />
      </div>
    </div>

    <TransferDialog
      ref="transferDialogRef"
      :agent-cards="agentCards"
      @transferred="refreshSoon"
    />
  </div>
</template>
