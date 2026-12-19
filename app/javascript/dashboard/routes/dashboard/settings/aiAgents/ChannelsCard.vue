<script setup>
import { ref, watch } from 'vue';
import Button from 'dashboard/components-next/button/Button.vue';

// Which channels the AI agents answer and the agent that takes the first message of each.
// "Desligado" leaves the channel to people only: the migration goes channel by channel.
const props = defineProps({
  channels: { type: Array, required: true },
  agents: { type: Array, required: true },
  isSaving: { type: Boolean, default: false },
});

const emit = defineEmits(['save']);

const choices = ref({});

watch(
  () => props.channels,
  channels => {
    choices.value = Object.fromEntries(
      channels.map(channel => [channel.inbox_id, channel.ai_agent_id || ''])
    );
  },
  { immediate: true }
);

const save = () => {
  emit(
    'save',
    props.channels.map(channel => ({
      inbox_id: channel.inbox_id,
      ai_agent_id: choices.value[channel.inbox_id] || null,
    }))
  );
};
</script>

<template>
  <section
    class="flex flex-col gap-3 p-4 rounded-xl outline outline-1 outline-n-weak bg-n-solid-1"
  >
    <div class="flex flex-col gap-0.5">
      <span class="text-heading-3 text-n-slate-12">
        {{ $t('AI_AGENTS.CHANNELS.TITLE') }}
      </span>
      <span class="text-label-small text-n-slate-11">
        {{ $t('AI_AGENTS.CHANNELS.HELP') }}
      </span>
    </div>
    <div class="grid gap-2 sm:grid-cols-2">
      <label
        v-for="channel in channels"
        :key="channel.inbox_id"
        class="flex items-center gap-2 text-body-main text-n-slate-12"
      >
        <span class="flex-1 truncate">{{ channel.name }}</span>
        <select v-model="choices[channel.inbox_id]" class="!mb-0 !w-48">
          <option value="">{{ $t('AI_AGENTS.CHANNELS.OFF') }}</option>
          <option
            v-for="agent in agents.filter(item => item.active)"
            :key="agent.id"
            :value="agent.id"
          >
            {{ agent.name }}
          </option>
        </select>
      </label>
    </div>
    <div>
      <Button
        :label="$t('AI_AGENTS.CHANNELS.SAVE')"
        :is-loading="isSaving"
        sm
        @click="save"
      />
    </div>
  </section>
</template>
