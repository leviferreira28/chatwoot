<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import AiAgentsAPI from 'dashboard/api/aiAgents';
import { usageLevel, usageRate } from './modelUsage';

// "Uso do modelo reserva": how the agents' answers of the period went, the same error grouped
// with how many times it happened, and each answer that needed a reserve model or failed, with
// a link to its conversation. Read from the conversations' AI logs.
const props = defineProps({
  agentNames: { type: Array, default: () => [] },
});

const agent = defineModel('agent', { type: String, default: '' });

const PERIODS = ['today', '7', '30'];
const LEVEL_CLASSES = {
  warn: 'bg-n-amber-3 text-n-amber-11',
  alert: 'bg-n-ruby-3 text-n-ruby-11',
};

const { t } = useI18n();
const { accountScopedUrl } = useAccount();
const period = ref('today');
const usage = ref({ agents: [], items: [], groups: [] });
const isLoading = ref(false);

const load = async () => {
  isLoading.value = true;
  try {
    const { data } = await AiAgentsAPI.modelUsage(
      period.value,
      agent.value || undefined
    );
    usage.value = data;
  } catch (error) {
    useAlert(t('AI_AGENTS.USAGE.ERROR'));
  } finally {
    isLoading.value = false;
  }
};

watch([period, agent], load, { immediate: true });

const options = computed(() => [
  ...new Set([...props.agentNames, ...usage.value.agents.map(row => row.name)]),
]);

const when = value =>
  new Date(value).toLocaleString('pt-BR', {
    day: '2-digit',
    month: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
  });

const conversationLink = id => accountScopedUrl(`conversations/${id}`);
</script>

<template>
  <div class="flex flex-col gap-5">
    <div class="flex flex-wrap items-center gap-2">
      <div class="flex gap-1 p-1 rounded-lg bg-n-alpha-1">
        <button
          v-for="item in PERIODS"
          :key="item"
          type="button"
          class="px-3 py-1 rounded-md text-label-small"
          :class="
            period === item
              ? 'bg-n-solid-1 text-n-slate-12 shadow-sm'
              : 'text-n-slate-11'
          "
          @click="period = item"
        >
          {{ $t(`AI_AGENTS.USAGE.PERIODS.${item.toUpperCase()}`) }}
        </button>
      </div>
      <select v-model="agent" class="!mb-0 !w-auto">
        <option value="">{{ $t('AI_AGENTS.USAGE.ALL_AGENTS') }}</option>
        <option v-for="name in options" :key="name" :value="name">
          {{ name }}
        </option>
      </select>
      <span
        v-if="isLoading"
        class="i-lucide-loader-circle size-4 animate-spin text-n-slate-11"
      />
    </div>

    <p class="text-label-small text-n-slate-11">
      {{ $t('AI_AGENTS.USAGE.HELP') }}
    </p>

    <section class="flex flex-col gap-2">
      <h3 class="text-heading-3 text-n-slate-12">
        {{ $t('AI_AGENTS.USAGE.BY_AGENT') }}
      </h3>
      <p v-if="!usage.agents.length" class="text-body-main text-n-slate-11">
        {{ $t('AI_AGENTS.USAGE.EMPTY') }}
      </p>
      <table v-else class="w-full text-body-main">
        <thead>
          <tr class="text-label-small text-n-slate-11 text-start">
            <th class="py-1 text-start">{{ $t('AI_AGENTS.USAGE.AGENT') }}</th>
            <th class="py-1 text-end">{{ $t('AI_AGENTS.USAGE.ANSWERS') }}</th>
            <th class="py-1 text-end">{{ $t('AI_AGENTS.USAGE.MAIN') }}</th>
            <th class="py-1 text-end">{{ $t('AI_AGENTS.USAGE.RESERVE') }}</th>
            <th class="py-1 text-end">{{ $t('AI_AGENTS.USAGE.FAILED') }}</th>
            <th class="py-1 text-end">{{ $t('AI_AGENTS.USAGE.RATE') }}</th>
          </tr>
        </thead>
        <tbody>
          <tr
            v-for="row in usage.agents"
            :key="row.name"
            class="border-t border-n-weak"
          >
            <td class="py-1.5 text-n-slate-12">{{ row.name }}</td>
            <td class="py-1.5 text-end">{{ row.total }}</td>
            <td class="py-1.5 text-end">
              {{ row.total - row.reserve - row.failed }}
            </td>
            <td class="py-1.5 text-end">{{ row.reserve }}</td>
            <td class="py-1.5 text-end">{{ row.failed }}</td>
            <td class="py-1.5 text-end">
              <span
                class="px-1.5 py-0.5 rounded-md text-label-small"
                :class="LEVEL_CLASSES[usageLevel(row)] || 'text-n-slate-11'"
              >
                {{ usageRate(row) }}%
              </span>
            </td>
          </tr>
        </tbody>
      </table>
    </section>

    <section v-if="usage.groups.length" class="flex flex-col gap-2">
      <h3 class="text-heading-3 text-n-slate-12">
        {{ $t('AI_AGENTS.USAGE.GROUPS') }}
      </h3>
      <div
        v-for="group in usage.groups"
        :key="`${group.model}-${group.error}`"
        class="flex items-start gap-3 p-3 rounded-lg bg-n-alpha-1"
      >
        <span
          class="px-2 py-0.5 rounded-md text-label-small bg-n-ruby-3 text-n-ruby-11"
        >
          {{ $t('AI_AGENTS.USAGE.TIMES', { count: group.count }) }}
        </span>
        <span class="flex flex-col min-w-0 gap-0.5">
          <code class="text-label-small text-n-slate-12">
            {{ group.model }}
          </code>
          <span class="text-label-small text-n-slate-11 break-words">
            {{ group.error }}
          </span>
          <span class="text-label-small text-n-slate-10">
            {{ $t('AI_AGENTS.USAGE.LAST_AT', { when: when(group.last_at) }) }}
          </span>
        </span>
      </div>
    </section>

    <section v-if="usage.items.length" class="flex flex-col gap-2">
      <h3 class="text-heading-3 text-n-slate-12">
        {{ $t('AI_AGENTS.USAGE.ITEMS') }}
      </h3>
      <div
        v-for="(item, index) in usage.items"
        :key="index"
        class="flex flex-col gap-1 p-3 rounded-lg outline outline-1 outline-n-weak"
      >
        <div class="flex flex-wrap items-center gap-2 text-label-small">
          <span class="text-n-slate-12">{{ when(item.at) }}</span>
          <span class="text-n-slate-11">{{ item.agent }}</span>
          <a
            v-if="item.conversation_id"
            :href="conversationLink(item.conversation_id)"
            target="_blank"
            rel="noopener noreferrer"
            class="text-n-blue-11 hover:underline"
          >
            #{{ item.conversation_id }}
          </a>
          <span
            class="px-1.5 py-0.5 rounded-md"
            :class="
              item.kind === 'failed' ? LEVEL_CLASSES.alert : LEVEL_CLASSES.warn
            "
          >
            {{
              item.kind === 'failed'
                ? $t('AI_AGENTS.USAGE.KIND_FAILED')
                : $t('AI_AGENTS.USAGE.KIND_RESERVE', { model: item.model })
            }}
          </span>
        </div>
        <span
          v-for="(failure, position) in item.failures"
          :key="position"
          class="text-label-small text-n-slate-11 break-words"
        >
          <code class="text-n-slate-12">{{ failure.model }}</code>
          {{ failure.error }}
        </span>
      </div>
    </section>
  </div>
</template>
