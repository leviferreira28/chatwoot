<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import BulkActionsAPI from 'dashboard/api/bulkActions';
import { TRANSFER_TARGETS, transferFields } from 'dashboard/helper/supervision';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// Moves one or many conversations to another agent, to a team's queue or back to the
// queue. The move runs in the background, so the page refreshes shortly after.
const props = defineProps({
  agents: {
    type: Array,
    default: () => [],
  },
  teams: {
    type: Array,
    default: () => [],
  },
});

const emit = defineEmits(['transferred']);

const { t } = useI18n();

const dialogRef = ref(null);
const conversationIds = ref([]);
const excludedAgentId = ref(null);
const target = ref(TRANSFER_TARGETS.AGENT);
const agentId = ref(null);
const teamId = ref(null);
const isSaving = ref(false);

const targetLabels = computed(() => ({
  [TRANSFER_TARGETS.AGENT]: t('SUPERVISION.TRANSFER.TO_AGENT'),
  [TRANSFER_TARGETS.TEAM]: t('SUPERVISION.TRANSFER.TO_TEAM'),
  [TRANSFER_TARGETS.QUEUE]: t('SUPERVISION.TRANSFER.TO_QUEUE'),
}));
const stateLabels = computed(() => ({
  paused: t('SUPERVISION.AGENTS.STATES.PAUSED'),
  online: t('SUPERVISION.AGENTS.STATES.ONLINE'),
  busy: t('SUPERVISION.AGENTS.STATES.BUSY'),
  offline: t('SUPERVISION.AGENTS.STATES.OFFLINE'),
}));

const agentOptions = computed(() =>
  props.agents.filter(agent => agent.id !== excludedAgentId.value)
);
const isReady = computed(() => {
  if (!conversationIds.value.length) return false;
  if (target.value === TRANSFER_TARGETS.AGENT) return !!agentId.value;
  if (target.value === TRANSFER_TARGETS.TEAM) return !!teamId.value;
  return true;
});

const open = ({ ids, fromAgentId = null }) => {
  conversationIds.value = ids;
  excludedAgentId.value = fromAgentId;
  target.value = TRANSFER_TARGETS.AGENT;
  agentId.value = null;
  teamId.value = null;
  dialogRef.value.open();
};

const transfer = async () => {
  if (!isReady.value) return;
  isSaving.value = true;
  try {
    await BulkActionsAPI.create({
      type: 'Conversation',
      ids: conversationIds.value,
      fields: transferFields({
        target: target.value,
        agentId: agentId.value,
        teamId: teamId.value,
      }),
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

defineExpose({ open });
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
          v-for="option in Object.values(TRANSFER_TARGETS)"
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

      <select
        v-if="target === TRANSFER_TARGETS.AGENT"
        v-model="agentId"
        class="!mb-0"
      >
        <option :value="null" disabled>
          {{ $t('SUPERVISION.TRANSFER.PICK_AGENT') }}
        </option>
        <option v-for="agent in agentOptions" :key="agent.id" :value="agent.id">
          {{
            $t('SUPERVISION.TRANSFER.AGENT_OPTION', {
              name: agent.name,
              state: stateLabels[agent.state],
              open: agent.open,
            })
          }}
        </option>
      </select>
      <select
        v-else-if="target === TRANSFER_TARGETS.TEAM"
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
      <p v-else class="mb-0 text-body-main text-n-slate-11">
        {{ $t('SUPERVISION.TRANSFER.QUEUE_HINT') }}
      </p>
    </div>
  </Dialog>
</template>
