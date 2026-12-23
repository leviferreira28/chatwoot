<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import LiveMonitorAPI from 'dashboard/api/liveMonitor';
import InboxMigrationAPI from 'dashboard/api/inboxMigration';
import { useAdmin } from 'dashboard/composables/useAdmin';
import { migrationTargets } from 'dashboard/helper/inboxMigration';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import { teamsServingAllInboxes } from 'dashboard/helper/teamChannels';

// Moves one or many conversations to an agent, to a team's queue or back to the queue
// they came from. Any agent or team of the account can receive them; the agents the
// supervisor follows show their state and load.
const props = defineProps({
  // Agent cards of the monitor (state and open conversations)
  agentCards: {
    type: Array,
    default: () => [],
  },
});

const emit = defineEmits(['transferred']);

// CHANNEL: another inbox of the same WhatsApp number (administrators)
const TARGETS = Object.freeze({
  AGENT: 'agent',
  TEAM: 'team',
  QUEUE: 'queue',
  CHANNEL: 'channel',
});

const { t } = useI18n();
const agents = useMapGetter('agents/getAgents');
const allTeams = useMapGetter('teams/getTeams');
const inboxes = useMapGetter('inboxes/getInboxes');
const { isAdmin } = useAdmin();

const dialogRef = ref(null);
const conversationIds = ref([]);
const excludedAgentId = ref(null);
const target = ref(TARGETS.AGENT);
const agentId = ref(null);
const teamId = ref(null);
const inboxIds = ref([]);
const channelId = ref(null);
const isSaving = ref(false);

const targetLabels = computed(() => ({
  [TARGETS.AGENT]: t('SUPERVISION.TRANSFER.TO_AGENT'),
  [TARGETS.TEAM]: t('SUPERVISION.TRANSFER.TO_TEAM'),
  [TARGETS.QUEUE]: t('SUPERVISION.TRANSFER.TO_QUEUE'),
  [TARGETS.CHANNEL]: t('SUPERVISION.TRANSFER.TO_CHANNEL'),
}));

// Only the teams that serve every channel of the chosen conversations ("Canais do time")
const teams = computed(() =>
  teamsServingAllInboxes(allTeams.value, inboxIds.value)
);
const channelOptions = computed(() =>
  isAdmin.value ? migrationTargets(inboxes.value, inboxIds.value) : []
);
const targetOptions = computed(() =>
  Object.values(TARGETS).filter(
    option => option !== TARGETS.CHANNEL || channelOptions.value.length
  )
);
const stateLabels = computed(() => ({
  paused: t('SUPERVISION.STATES.PAUSED'),
  online: t('SUPERVISION.STATES.ONLINE'),
  busy: t('SUPERVISION.STATES.BUSY'),
  offline: t('SUPERVISION.STATES.OFFLINE'),
}));

const agentOptionLabel = agent => {
  const card = props.agentCards.find(item => item.id === agent.id);
  if (card) {
    return t('SUPERVISION.TRANSFER.AGENT_OPTION_LOAD', {
      name: agent.name,
      state: stateLabels.value[card.state],
      open: card.open,
    });
  }
  return t('SUPERVISION.TRANSFER.AGENT_OPTION', {
    name: agent.name,
    state: stateLabels.value[agent.availability_status] || '',
  });
};

const agentOptions = computed(() =>
  agents.value
    .filter(agent => agent.id !== excludedAgentId.value)
    .map(agent => ({ id: agent.id, label: agentOptionLabel(agent) }))
);

const isReady = computed(() => {
  if (!conversationIds.value.length) return false;
  if (target.value === TARGETS.AGENT) return !!agentId.value;
  if (target.value === TARGETS.TEAM) return !!teamId.value;
  if (target.value === TARGETS.CHANNEL) return !!channelId.value;
  return true;
});

const open = ({
  ids,
  fromAgentId = null,
  startOn = TARGETS.AGENT,
  sourceInboxIds = [],
}) => {
  conversationIds.value = ids;
  inboxIds.value = [...new Set(sourceInboxIds)];
  channelId.value = null;
  excludedAgentId.value = fromAgentId;
  target.value = startOn;
  agentId.value = null;
  teamId.value = null;
  dialogRef.value.open();
};

const moveToChannel = async () => {
  const { data } = await InboxMigrationAPI.moveConversations(
    conversationIds.value,
    channelId.value
  );
  useAlert(
    data.skipped
      ? t('INBOX_MIGRATION.SELECTION_DONE_SKIPPED', data)
      : t('INBOX_MIGRATION.SELECTION_DONE', data)
  );
};

const transfer = async () => {
  if (!isReady.value) return;
  isSaving.value = true;
  try {
    if (target.value === TARGETS.CHANNEL) {
      await moveToChannel();
      dialogRef.value.close();
      emit('transferred');
      return;
    }
    await LiveMonitorAPI.transfer({
      conversationIds: conversationIds.value,
      target: target.value,
      agentId: agentId.value,
      teamId: teamId.value,
    });
    useAlert(
      t('SUPERVISION.TRANSFER.DONE', { count: conversationIds.value.length })
    );
    dialogRef.value.close();
    emit('transferred');
  } catch (error) {
    useAlert(t('SUPERVISION.TRANSFER.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

defineExpose({ open, TARGETS });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('SUPERVISION.TRANSFER.TITLE', { count: conversationIds.length })"
    :confirm-button-label="$t('SUPERVISION.TRANSFER.CONFIRM')"
    :disable-confirm-button="!isReady"
    :is-loading="isSaving"
    width="md"
    @confirm="transfer"
  >
    <div class="flex flex-col gap-4">
      <div class="flex gap-1 p-0.5 rounded-lg bg-n-alpha-2">
        <button
          v-for="option in targetOptions"
          :key="option"
          type="button"
          class="flex-1 py-1.5 rounded-md text-label-small"
          :class="
            target === option
              ? 'bg-n-surface-1 text-n-slate-12 shadow-sm'
              : 'text-n-slate-11 hover:text-n-slate-12'
          "
          @click="target = option"
        >
          {{ targetLabels[option] }}
        </button>
      </div>

      <select v-if="target === TARGETS.AGENT" v-model="agentId" class="!mb-0">
        <option :value="null" disabled>
          {{ $t('SUPERVISION.TRANSFER.PICK_AGENT') }}
        </option>
        <option
          v-for="option in agentOptions"
          :key="option.id"
          :value="option.id"
        >
          {{ option.label }}
        </option>
      </select>
      <select
        v-else-if="target === TARGETS.TEAM"
        v-model="teamId"
        class="!mb-0"
      >
        <option :value="null" disabled>
          {{ $t('SUPERVISION.TRANSFER.PICK_TEAM') }}
        </option>
        <option v-for="team in teams" :key="team.id" :value="team.id">
          {{ team.name }}
        </option>
      </select>
      <template v-else-if="target === TARGETS.CHANNEL">
        <select v-model="channelId" class="!mb-0">
          <option :value="null" disabled>
            {{ $t('INBOX_MIGRATION.PICK') }}
          </option>
          <option
            v-for="inbox in channelOptions"
            :key="inbox.id"
            :value="inbox.id"
          >
            {{ inbox.name }}
          </option>
        </select>
        <p class="mb-0 text-label-small text-n-slate-11">
          {{ $t('INBOX_MIGRATION.HINT') }}
        </p>
      </template>
      <p v-else class="mb-0 text-body-main text-n-slate-11">
        {{ $t('SUPERVISION.TRANSFER.QUEUE_HINT') }}
      </p>
    </div>
  </Dialog>
</template>
