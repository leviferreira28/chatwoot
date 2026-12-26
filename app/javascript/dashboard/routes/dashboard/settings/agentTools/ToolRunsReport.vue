<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import AgentToolsAPI from 'dashboard/api/agentTools';
import Button from 'dashboard/components-next/button/Button.vue';

// "Ferramentas › Execuções": every call of the tools in the period, to look into errors. By
// default the tools of the integration open in the tab; "Todas" reads all of them. Finds the
// calls of one attendance by its number or protocol, shows each tool's failures and the same
// failure grouped, and opens a call with the whole message and the fields sent.
const props = defineProps({
  tools: { type: Array, required: true },
  integration: { type: String, default: '' },
});

const PERIODS = ['today', '7', '30'];
const STATUSES = ['success', 'refused', 'failed', 'blocked'];
const STATUS_CLASSES = {
  success: 'bg-n-teal-3 text-n-teal-11',
  refused: 'bg-n-amber-3 text-n-amber-11',
  failed: 'bg-n-ruby-3 text-n-ruby-11',
  blocked: 'bg-n-alpha-2 text-n-slate-11',
};

const { t } = useI18n();
const { accountScopedUrl } = useAccount();

const period = ref('7');
const scope = ref('integration');
const tool = ref('');
const status = ref('');
const agent = ref('');
const search = ref('');
const page = ref(1);
const report = ref({ payload: [], meta: {}, summary: [], groups: [] });
const openRun = ref(null);
const isLoading = ref(false);

const integrations = computed(() => [
  ...new Set(props.tools.map(item => item.integration)),
]);

const scopeTools = computed(() =>
  scope.value === 'all'
    ? props.tools
    : props.tools.filter(item => item.integration === scope.value)
);

const pages = computed(() =>
  Math.max(Math.ceil((report.value.meta.count || 0) / 25), 1)
);

const agents = computed(() => [
  ...new Set(report.value.payload.map(run => run.agent).filter(Boolean)),
]);

const load = async () => {
  isLoading.value = true;
  try {
    const { data } = await AgentToolsAPI.runs({
      period: period.value,
      tools: tool.value
        ? [tool.value]
        : scopeTools.value.map(item => item.name),
      status: status.value || undefined,
      agent: agent.value || undefined,
      search: search.value.trim() || undefined,
      page: page.value,
    });
    report.value = data;
  } catch (error) {
    useAlert(t('AGENT_TOOLS.RUNS.ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const reload = () => {
  if (page.value === 1) {
    load();
  } else {
    page.value = 1;
  }
};

watch(
  () => props.integration,
  value => {
    scope.value = value || 'all';
  },
  { immediate: true }
);
watch(scope, () => {
  tool.value = '';
});
watch([period, scope, tool, status, agent], reload);
watch(page, load);
load();

const filterTool = name => {
  tool.value = name;
};

const when = value =>
  new Date(value).toLocaleString('pt-BR', {
    day: '2-digit',
    month: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
  });

const conversationLink = id => accountScopedUrl(`conversations/${id}`);

const toggle = run => {
  openRun.value = openRun.value === run.id ? null : run.id;
};

defineExpose({ load });
</script>

<template>
  <section class="flex flex-col gap-4">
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
          {{ $t(`AGENT_TOOLS.RUNS.PERIODS.${item.toUpperCase()}`) }}
        </button>
      </div>
      <select v-model="scope" class="!mb-0 !w-auto">
        <option value="all">
          {{ $t('AGENT_TOOLS.RUNS.ALL_INTEGRATIONS') }}
        </option>
        <option v-for="item in integrations" :key="item" :value="item">
          {{ $t(`AGENT_TOOLS.INTEGRATION.${item}`) }}
        </option>
      </select>
      <select v-model="tool" class="!mb-0 !w-auto">
        <option value="">{{ $t('AGENT_TOOLS.RUNS.ALL_TOOLS') }}</option>
        <option v-for="item in scopeTools" :key="item.name" :value="item.name">
          {{ item.name }}
        </option>
      </select>
      <select v-model="status" class="!mb-0 !w-auto">
        <option value="">{{ $t('AGENT_TOOLS.RUNS.ALL_STATUSES') }}</option>
        <option v-for="item in STATUSES" :key="item" :value="item">
          {{ $t(`AGENT_TOOLS.LOG.STATUS.${item}`) }}
        </option>
      </select>
      <select v-model="agent" class="!mb-0 !w-auto">
        <option value="">{{ $t('AGENT_TOOLS.RUNS.ALL_AGENTS') }}</option>
        <option v-for="item in agents" :key="item" :value="item">
          {{ item }}
        </option>
      </select>
      <form class="flex items-center gap-1" @submit.prevent="reload">
        <input
          v-model="search"
          type="search"
          class="!mb-0 !w-56"
          :placeholder="$t('AGENT_TOOLS.RUNS.SEARCH')"
          :aria-label="$t('AGENT_TOOLS.RUNS.SEARCH')"
        />
        <Button
          icon="i-lucide-search"
          :is-loading="isLoading"
          slate
          faded
          sm
          type="submit"
        />
      </form>
    </div>

    <div v-if="report.summary.length" class="flex flex-wrap gap-2">
      <button
        v-for="row in report.summary"
        :key="row.tool"
        type="button"
        class="flex flex-col items-start gap-0.5 px-3 py-2 rounded-lg outline outline-1 text-start"
        :class="
          tool === row.tool ? 'outline-n-blue-8 bg-n-blue-2' : 'outline-n-weak'
        "
        @click="filterTool(tool === row.tool ? '' : row.tool)"
      >
        <code class="text-label-small text-n-slate-12">{{ row.tool }}</code>
        <span class="text-label-small text-n-slate-11">
          {{
            $t('AGENT_TOOLS.RUNS.SUMMARY', {
              total: row.total,
              failures: row.failures,
            })
          }}
        </span>
      </button>
    </div>

    <section v-if="report.groups.length" class="flex flex-col gap-2">
      <h3 class="m-0 text-heading-3 text-n-slate-12">
        {{ $t('AGENT_TOOLS.RUNS.GROUPS') }}
      </h3>
      <div
        v-for="group in report.groups"
        :key="`${group.tool}-${group.status}-${group.message}`"
        class="flex items-start gap-3 p-3 rounded-lg bg-n-alpha-1"
      >
        <span
          class="px-2 py-0.5 rounded-md text-label-small"
          :class="STATUS_CLASSES[group.status]"
        >
          {{ $t('AGENT_TOOLS.RUNS.TIMES', { count: group.count }) }}
        </span>
        <span class="flex flex-col min-w-0 gap-0.5">
          <code class="text-label-small text-n-slate-12">{{ group.tool }}</code>
          <span class="text-label-small text-n-slate-11 break-words">
            {{ group.message }}
          </span>
          <span class="text-label-small text-n-slate-10">
            {{ $t('AGENT_TOOLS.RUNS.LAST_AT', { when: when(group.last_at) }) }}
          </span>
        </span>
      </div>
    </section>

    <section class="flex flex-col gap-2">
      <h3 class="m-0 text-heading-3 text-n-slate-12">
        {{ $t('AGENT_TOOLS.RUNS.TITLE', { count: report.meta.count || 0 }) }}
      </h3>
      <p
        v-if="!report.payload.length"
        class="m-0 text-body-main text-n-slate-11"
      >
        {{ $t('AGENT_TOOLS.RUNS.EMPTY') }}
      </p>
      <ul v-else class="flex flex-col p-0 m-0 list-none divide-y divide-n-weak">
        <li v-for="run in report.payload" :key="run.id" class="py-2">
          <button
            type="button"
            class="flex flex-wrap items-center w-full gap-2 text-start text-label-small"
            @click="toggle(run)"
          >
            <span
              class="px-1.5 py-0.5 rounded-md"
              :class="STATUS_CLASSES[run.status]"
            >
              {{ $t(`AGENT_TOOLS.LOG.STATUS.${run.status}`) }}
            </span>
            <code class="text-n-slate-12">{{ run.tool }}</code>
            <span v-if="run.agent" class="text-n-slate-11">{{
              run.agent
            }}</span>
            <span v-if="run.simulated" class="text-n-slate-11">
              {{ $t('AGENT_TOOLS.LOG.SIMULATED') }}
            </span>
            <span v-if="run.conversation_display_id" class="text-n-slate-11">
              {{
                $t('AGENT_TOOLS.LOG.CONVERSATION', {
                  id: run.conversation_display_id,
                })
              }}
            </span>
            <span class="text-n-slate-10 ms-auto">
              {{ when(run.created_at) }} ·
              {{ $t('AGENT_TOOLS.RUNS.DURATION', { ms: run.duration_ms }) }}
            </span>
          </button>
          <p
            v-if="openRun !== run.id"
            class="m-0 mt-0.5 text-label-small text-n-slate-11 line-clamp-1"
          >
            {{ run.message }}
          </p>
          <div
            v-else
            class="flex flex-col gap-2 p-3 mt-2 rounded-lg bg-n-alpha-1 text-label-small"
          >
            <span class="text-n-slate-12 whitespace-pre-wrap break-words">
              {{ run.message }}
            </span>
            <div
              v-if="run.conversation_display_id"
              class="flex flex-wrap gap-3"
            >
              <a
                :href="conversationLink(run.conversation_display_id)"
                target="_blank"
                rel="noopener noreferrer"
                class="text-n-blue-11 hover:underline"
              >
                {{
                  $t('AGENT_TOOLS.RUNS.OPEN_CONVERSATION', {
                    id: run.conversation_display_id,
                  })
                }}
              </a>
              <span v-if="run.protocol" class="text-n-slate-11">
                {{
                  $t('AGENT_TOOLS.RUNS.PROTOCOL', { protocol: run.protocol })
                }}
              </span>
            </div>
            <div
              v-if="Object.keys(run.input || {}).length"
              class="flex flex-col"
            >
              <span class="text-n-slate-11">
                {{ $t('AGENT_TOOLS.RUNS.INPUT') }}
              </span>
              <code
                v-for="(value, key) in run.input"
                :key="key"
                class="text-n-slate-12 break-words"
              >
                {{ key }}: {{ value }}
              </code>
            </div>
          </div>
        </li>
      </ul>
      <div v-if="pages > 1" class="flex items-center gap-2">
        <Button
          icon="i-lucide-chevron-left"
          slate
          faded
          xs
          :disabled="page === 1"
          @click="page -= 1"
        />
        <span class="text-label-small text-n-slate-11">
          {{ $t('AGENT_TOOLS.RUNS.PAGE', { page, pages }) }}
        </span>
        <Button
          icon="i-lucide-chevron-right"
          slate
          faded
          xs
          :disabled="page >= pages"
          @click="page += 1"
        />
      </div>
    </section>
  </section>
</template>
