<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Avatar from 'next/avatar/Avatar.vue';
import {
  availabilityOf,
  sortAgentsForTransfer,
} from 'dashboard/helper/transferAgents';
import { transferTeams } from 'dashboard/helper/teamChannels';

// Transfers the conversation to a colleague or to a team. Used by the queue bar (which
// also takes the conversation out of the bot) and by the header shortcut. Colleagues show
// their status, available first; picking someone offline or on a break warns that the
// conversation will wait for them to start it.
const props = defineProps({
  conversation: { type: Object, required: true },
  reopen: { type: Boolean, default: false },
});

const { t } = useI18n();
const store = useStore();
const agents = useMapGetter('agents/getAgents');
const allTeams = useMapGetter('teams/getTeams');
// Only the teams that serve the conversation's channel ("Canais do time")
const teams = computed(() =>
  transferTeams(
    allTeams.value,
    props.conversation.inbox_id,
    props.conversation.meta?.team?.id
  )
);

const TARGETS = { AGENT: 'agent', TEAM: 'team' };

const dialogRef = ref(null);
const target = ref(TARGETS.AGENT);
const agentId = ref(null);
const teamId = ref(null);
const isBusy = ref(false);

const sortedAgents = computed(() => sortAgentsForTransfer(agents.value));

const selectedAgent = computed(() =>
  agents.value.find(agent => agent.id === agentId.value)
);

const unavailableWarning = computed(() => {
  if (target.value !== TARGETS.AGENT || !selectedAgent.value) return '';
  const status = availabilityOf(selectedAgent.value);
  if (status === 'online') return '';
  return status === 'busy'
    ? t('CONVERSATION_QUEUE.AGENT_BUSY_WARNING', {
        agent: selectedAgent.value.name,
      })
    : t('CONVERSATION_QUEUE.AGENT_OFFLINE_WARNING', {
        agent: selectedAgent.value.name,
      });
});

const statusLabel = agent =>
  ({
    online: t('CONVERSATION_QUEUE.AGENT_STATUS.ONLINE'),
    busy: t('CONVERSATION_QUEUE.AGENT_STATUS.BUSY'),
    offline: t('CONVERSATION_QUEUE.AGENT_STATUS.OFFLINE'),
  })[availabilityOf(agent)];

const isReady = computed(() =>
  target.value === TARGETS.AGENT ? !!agentId.value : !!teamId.value
);

const open = () => {
  target.value = TARGETS.AGENT;
  agentId.value = null;
  teamId.value = null;
  store.dispatch('agents/get');
  store.dispatch('teams/get');
  dialogRef.value.open();
};

const transfer = async () => {
  isBusy.value = true;
  const conversationId = props.conversation.id;
  try {
    if (target.value === TARGETS.AGENT) {
      await store.dispatch('assignAgent', {
        conversationId,
        agentId: agentId.value,
      });
    } else {
      await store.dispatch('assignTeam', {
        conversationId,
        teamId: teamId.value,
      });
    }
    if (props.reopen && props.conversation.status !== 'open') {
      await store.dispatch('toggleStatus', { conversationId, status: 'open' });
    }
    useAlert(t('CONVERSATION_QUEUE.FORWARDED'));
    dialogRef.value.close();
  } catch (error) {
    useAlert(t('CONVERSATION_QUEUE.ERROR'));
  } finally {
    isBusy.value = false;
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('CONVERSATION_QUEUE.FORWARD_TITLE')"
    :confirm-button-label="$t('CONVERSATION_QUEUE.FORWARD')"
    :disable-confirm-button="!isReady"
    :is-loading="isBusy"
    width="md"
    @confirm="transfer"
  >
    <div class="flex flex-col gap-4">
      <div class="flex gap-1 p-0.5 rounded-lg bg-n-alpha-2">
        <button
          v-for="option in Object.values(TARGETS)"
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
          {{
            option === TARGETS.AGENT
              ? $t('CONVERSATION_QUEUE.TO_AGENT')
              : $t('CONVERSATION_QUEUE.TO_TEAM')
          }}
        </button>
      </div>
      <div v-if="target === TARGETS.AGENT" class="flex flex-col gap-2">
        <p class="text-label-small text-n-slate-11">
          {{ $t('CONVERSATION_QUEUE.PICK_AGENT') }}
        </p>
        <ul
          class="flex flex-col max-h-64 overflow-y-auto rounded-lg outline outline-1 -outline-offset-1 outline-n-weak"
        >
          <li v-for="agent in sortedAgents" :key="agent.id">
            <button
              type="button"
              class="flex items-center w-full gap-2 px-3 py-2 text-start"
              :class="
                agentId === agent.id
                  ? 'bg-n-blue-2 text-n-blue-11'
                  : 'text-n-slate-12 hover:bg-n-alpha-2'
              "
              @click="agentId = agent.id"
            >
              <Avatar
                :src="agent.thumbnail"
                :name="agent.name"
                :status="agent.availability_status"
                :size="24"
                rounded-full
                class="flex-shrink-0"
              />
              <span class="flex-1 min-w-0 truncate text-body-main">
                {{ agent.name }}
              </span>
              <span class="flex-shrink-0 text-label-small text-n-slate-11">
                {{ statusLabel(agent) }}
              </span>
            </button>
          </li>
        </ul>
        <p
          v-if="unavailableWarning"
          class="flex items-start gap-2 px-3 py-2 rounded-lg bg-n-amber-2 text-n-amber-11 text-label-small"
        >
          <span class="i-lucide-triangle-alert size-4 flex-shrink-0" />
          {{ unavailableWarning }}
        </p>
      </div>
      <select v-else v-model="teamId" class="!mb-0">
        <option :value="null" disabled>
          {{ $t('CONVERSATION_QUEUE.PICK_TEAM') }}
        </option>
        <option v-for="team in teams" :key="team.id" :value="team.id">
          {{ team.name }}
        </option>
      </select>
    </div>
  </Dialog>
</template>
