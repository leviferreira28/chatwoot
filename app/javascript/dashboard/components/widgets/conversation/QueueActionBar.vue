<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { QUEUE_STATES } from 'dashboard/helper/conversationQueue';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// Shown instead of the reply box while the conversation waits in the queue or is with the
// bot: the agent reads it, then takes it or forwards it to a colleague or a team
const props = defineProps({
  conversation: { type: Object, required: true },
  state: { type: String, required: true },
});

const { t } = useI18n();
const store = useStore();
const currentUser = useMapGetter('getCurrentUser');
const agents = useMapGetter('agents/getAgents');
const teams = useMapGetter('teams/getTeams');

const TARGETS = { AGENT: 'agent', TEAM: 'team' };

const dialogRef = ref(null);
const target = ref(TARGETS.AGENT);
const agentId = ref(null);
const teamId = ref(null);
const isBusy = ref(false);

const message = computed(() =>
  props.state === QUEUE_STATES.AUTOMATION
    ? t('CONVERSATION_QUEUE.AUTOMATION')
    : t('CONVERSATION_QUEUE.WAITING')
);
const isReady = computed(() =>
  target.value === TARGETS.AGENT ? !!agentId.value : !!teamId.value
);

// Out of the bot, the conversation goes back to open for the agent
const openForAgents = async () => {
  if (props.conversation.status === 'open') return;
  await store.dispatch('toggleStatus', {
    conversationId: props.conversation.id,
    status: 'open',
  });
};

const take = async () => {
  isBusy.value = true;
  try {
    await store.dispatch('assignAgent', {
      conversationId: props.conversation.id,
      agentId: currentUser.value.id,
    });
    await openForAgents();
    useAlert(t('CONVERSATION_QUEUE.TAKEN'));
  } catch (error) {
    useAlert(t('CONVERSATION_QUEUE.ERROR'));
  } finally {
    isBusy.value = false;
  }
};

const openForward = () => {
  target.value = TARGETS.AGENT;
  agentId.value = null;
  teamId.value = null;
  store.dispatch('agents/get');
  store.dispatch('teams/get');
  dialogRef.value.open();
};

const forward = async () => {
  isBusy.value = true;
  try {
    if (target.value === TARGETS.AGENT) {
      await store.dispatch('assignAgent', {
        conversationId: props.conversation.id,
        agentId: agentId.value,
      });
    } else {
      await store.dispatch('assignTeam', {
        conversationId: props.conversation.id,
        teamId: teamId.value,
      });
    }
    await openForAgents();
    useAlert(t('CONVERSATION_QUEUE.FORWARDED'));
    dialogRef.value.close();
  } catch (error) {
    useAlert(t('CONVERSATION_QUEUE.ERROR'));
  } finally {
    isBusy.value = false;
  }
};
</script>

<template>
  <div
    class="flex flex-wrap items-center justify-between gap-3 mx-2 my-2 px-4 py-3 rounded-xl bg-n-solid-2 outline outline-1 outline-n-weak"
  >
    <div class="flex items-center gap-2 min-w-0">
      <span
        class="size-4 flex-shrink-0 text-n-amber-11"
        :class="
          state === QUEUE_STATES.AUTOMATION ? 'i-lucide-bot' : 'i-lucide-clock'
        "
      />
      <span class="text-sm text-n-slate-12">{{ message }}</span>
    </div>
    <div class="flex items-center gap-2">
      <Button
        :label="$t('CONVERSATION_QUEUE.FORWARD')"
        icon="i-lucide-forward"
        slate
        faded
        sm
        :disabled="isBusy"
        @click="openForward"
      />
      <Button
        :label="$t('CONVERSATION_QUEUE.TAKE')"
        icon="i-lucide-hand"
        sm
        :is-loading="isBusy"
        @click="take"
      />
    </div>

    <Dialog
      ref="dialogRef"
      :title="$t('CONVERSATION_QUEUE.FORWARD_TITLE')"
      :confirm-button-label="$t('CONVERSATION_QUEUE.FORWARD')"
      :disable-confirm-button="!isReady"
      :is-loading="isBusy"
      width="md"
      @confirm="forward"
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
  </div>
</template>
