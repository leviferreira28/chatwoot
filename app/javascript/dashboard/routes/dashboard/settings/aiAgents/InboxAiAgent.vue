<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import AiAgentsAPI from 'dashboard/api/aiAgents';
import InboxesAPI from 'dashboard/api/inboxes';
import Button from 'dashboard/components-next/button/Button.vue';

// "Agente de IA" of one channel, on its settings and on the last step of its creation: the
// AI agent that takes the first message, or none (people only). The same link the agent's
// Canais step sets. With saveButton off, the creation step calls save() itself.
const props = defineProps({
  inboxId: { type: [Number, String], required: true },
  saveButton: { type: Boolean, default: true },
});

const { t } = useI18n();

const agents = ref([]);
const current = ref(null);
const choice = ref('');
const botName = ref('');
const isSaving = ref(false);

const inboxId = computed(() => Number(props.inboxId));
const activeAgents = computed(() => agents.value.filter(agent => agent.active));
// Locked: a transport of a hybrid channel never gets an agent, and a channel with an agent
// changes to another only after "Nenhum" is saved
const transportFor = computed(() => current.value?.transport_for || '');
const currentAgentId = computed(() => current.value?.ai_agent_id || null);
const currentAgentName = computed(
  () => agents.value.find(agent => agent.id === currentAgentId.value)?.name
);

const load = async () => {
  const { data } = await AiAgentsAPI.get();
  agents.value = data.payload;
  current.value =
    data.channels.find(channel => channel.inbox_id === inboxId.value) || null;
  choice.value = current.value?.ai_agent_id || '';
  try {
    const { data: bot } = await InboxesAPI.getAgentBot(inboxId.value);
    botName.value = bot.agent_bot?.name || '';
  } catch {
    botName.value = '';
  }
};

// Turning the AI on is confirmed first: from then on it answers customers here. Returns
// false when nothing was saved.
const save = async () => {
  const chosen = choice.value || null;
  if (chosen === (current.value?.ai_agent_id || null)) return true;
  const name = current.value?.name || '';
  if (
    chosen &&
    !current.value?.ai_agent_id &&
    // eslint-disable-next-line no-alert
    !window.confirm(t('AI_AGENTS.CHANNELS.CONFIRM_ON', { names: name }))
  )
    return false;

  isSaving.value = true;
  try {
    await AiAgentsAPI.saveChannels([
      { inbox_id: inboxId.value, ai_agent_id: chosen },
    ]);
    await load();
    if (props.saveButton) useAlert(t('AI_AGENTS.INBOX.SAVED'));
    return true;
  } catch (error) {
    useAlert(error?.response?.data?.message || t('AI_AGENTS.ERROR'));
    return false;
  } finally {
    isSaving.value = false;
  }
};

onMounted(load);

defineExpose({ save });
</script>

<template>
  <div class="flex flex-col gap-2">
    <label class="flex flex-col gap-1 text-label text-n-slate-12">
      {{ $t('AI_AGENTS.INBOX.LABEL') }}
      <select
        v-model="choice"
        class="!mb-0"
        :disabled="Boolean(transportFor) && !currentAgentId"
      >
        <option value="">{{ $t('AI_AGENTS.INBOX.NONE') }}</option>
        <option
          v-for="agent in activeAgents"
          :key="agent.id"
          :value="agent.id"
          :disabled="Boolean(currentAgentId) && agent.id !== currentAgentId"
        >
          {{ agent.name }} ({{ agent.role }})
        </option>
      </select>
    </label>
    <span
      v-if="transportFor"
      class="flex items-center gap-1 text-label-small text-n-slate-11"
    >
      <span class="i-lucide-lock size-3 flex-shrink-0" />
      {{ $t('AI_AGENTS.CHANNELS.LOCK_TRANSPORT', { hybrid: transportFor }) }}
    </span>
    <span
      v-else-if="currentAgentId"
      class="flex items-center gap-1 text-label-small text-n-slate-11"
    >
      <span class="i-lucide-lock size-3 flex-shrink-0" />
      {{ $t('AI_AGENTS.INBOX.LOCK_CHANGE', { name: currentAgentName || '-' }) }}
    </span>
    <span class="text-label-small text-n-slate-11">
      {{ $t('AI_AGENTS.INBOX.HINT') }}
    </span>
    <span
      v-if="choice && botName"
      class="px-3 py-2 rounded-lg bg-n-amber-3 text-n-amber-11 text-label-small"
    >
      {{ $t('AI_AGENTS.INBOX.BOT_WARNING', { name: botName }) }}
    </span>
    <div v-if="saveButton">
      <Button
        type="button"
        :label="$t('AI_AGENTS.INBOX.SAVE')"
        :is-loading="isSaving"
        sm
        @click="save"
      />
    </div>
  </div>
</template>
