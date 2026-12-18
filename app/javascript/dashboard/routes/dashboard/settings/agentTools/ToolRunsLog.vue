<script setup>
import { computed, onMounted, ref } from 'vue';
import AgentToolsAPI from 'dashboard/api/agentTools';
import Button from 'dashboard/components-next/button/Button.vue';
import { dynamicTime } from 'shared/helpers/timeHelper';

// The latest calls of the tools of one integration, by agents in conversations and by tests
const props = defineProps({
  toolNames: { type: Array, required: true },
});

const STATUS_CLASSES = {
  success: 'text-n-teal-11',
  refused: 'text-n-amber-11',
  failed: 'text-n-ruby-11',
  blocked: 'text-n-slate-11',
};

const allRuns = ref([]);
const runs = computed(() =>
  allRuns.value.filter(run => props.toolNames.includes(run.tool))
);
const isLoading = ref(false);

const load = async () => {
  isLoading.value = true;
  try {
    const { data } = await AgentToolsAPI.runs();
    allRuns.value = data.payload;
  } finally {
    isLoading.value = false;
  }
};

const timeOf = run => dynamicTime(new Date(run.created_at).getTime() / 1000);

defineExpose({ load });

onMounted(load);
</script>

<template>
  <section class="flex flex-col gap-3">
    <div class="flex items-center gap-2">
      <h3 class="m-0 text-heading-3 text-n-slate-12">
        {{ $t('AGENT_TOOLS.LOG.TITLE') }}
      </h3>
      <Button
        v-tooltip.top="$t('AGENT_TOOLS.LOG.REFRESH')"
        icon="i-lucide-refresh-cw"
        :is-loading="isLoading"
        slate
        ghost
        xs
        @click="load"
      />
    </div>
    <p v-if="!runs.length" class="m-0 text-body-main text-n-slate-11">
      {{ $t('AGENT_TOOLS.LOG.EMPTY') }}
    </p>
    <ul v-else class="m-0 p-0 list-none flex flex-col divide-y divide-n-weak">
      <li v-for="run in runs" :key="run.id" class="flex flex-col gap-0.5 py-2">
        <div class="flex flex-wrap items-center gap-2 text-label-small">
          <code class="text-n-slate-12">{{ run.tool }}</code>
          <span :class="STATUS_CLASSES[run.status]">
            {{ $t(`AGENT_TOOLS.LOG.STATUS.${run.status}`) }}
          </span>
          <span v-if="run.agent" class="text-n-slate-11">{{ run.agent }}</span>
          <span v-if="run.simulated" class="text-n-slate-11">
            ({{ $t('AGENT_TOOLS.LOG.SIMULATED') }})
          </span>
          <span v-if="run.conversation_display_id" class="text-n-slate-11">
            {{
              $t('AGENT_TOOLS.LOG.CONVERSATION', {
                id: run.conversation_display_id,
              })
            }}
          </span>
          <span class="text-n-slate-10 ms-auto">
            {{ timeOf(run) }} · {{ run.duration_ms }} ms
          </span>
        </div>
        <span class="text-label-small text-n-slate-11 line-clamp-2">
          {{ run.message }}
        </span>
      </li>
    </ul>
  </section>
</template>
