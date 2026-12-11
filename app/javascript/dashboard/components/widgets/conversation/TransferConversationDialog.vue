<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// Transfers the conversation to a colleague or to a team. Used by the queue bar (which
// also takes the conversation out of the bot) and by the header shortcut.
const props = defineProps({
  conversation: { type: Object, required: true },
  reopen: { type: Boolean, default: false },
});

const { t } = useI18n();
const store = useStore();
const agents = useMapGetter('agents/getAgents');
const teams = useMapGetter('teams/getTeams');

const TARGETS = { AGENT: 'agent', TEAM: 'team' };

const dialogRef = ref(null);
const target = ref(TARGETS.AGENT);
const agentId = ref(null);
const teamId = ref(null);
const isBusy = ref(false);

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
      <select v-if="target === TARGETS.AGENT" v-model="agentId" class="!mb-0">
        <option :value="null" disabled>
          {{ $t('CONVERSATION_QUEUE.PICK_AGENT') }}
        </option>
        <option v-for="agent in agents" :key="agent.id" :value="agent.id">
          {{ agent.name }}
        </option>
      </select>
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
