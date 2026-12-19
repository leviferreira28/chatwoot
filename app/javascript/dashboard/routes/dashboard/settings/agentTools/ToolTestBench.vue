<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import AgentToolsAPI from 'dashboard/api/agentTools';
import Button from 'dashboard/components-next/button/Button.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';

// Runs a tool as an agent would, in a test session of the administrator: HubSoft is asked
// for real, actions are only simulated, and the session keeps the customer between runs.
const props = defineProps({
  tools: { type: Array, required: true },
  // The tool picked with "Testar" on its card
  selected: { type: String, default: '' },
});

const emit = defineEmits(['ran']);

const { t } = useI18n();

const toolName = ref('');
const phone = ref('');
const newSession = ref(true);
const argumentValues = ref({});
const isRunning = ref(false);
const result = ref(null);
const session = ref(null);

const selectedTool = computed(() =>
  props.tools.find(tool => tool.name === toolName.value)
);
const parameterNames = computed(() =>
  Object.keys(selectedTool.value?.parameters?.properties || {})
);

watch(
  () => props.tools,
  tools => {
    const inList = tools.some(tool => tool.name === toolName.value);
    if (!inList) toolName.value = tools[0]?.name || '';
  },
  { immediate: true }
);

watch(
  () => props.selected,
  name => {
    if (name) toolName.value = name;
  },
  { immediate: true }
);

watch(toolName, () => {
  argumentValues.value = {};
});

const resultText = computed(() => {
  if (!result.value) return '';
  const { envios, ...answer } = result.value;
  return JSON.stringify(answer, null, 2);
});

const sent = computed(() => result.value?.envios || []);

const sessionText = computed(() => {
  if (!session.value) return '';
  return t('AGENT_TOOLS.TEST.SESSION', {
    customers: session.value.customers,
    contracts: session.value.contracts,
    selected: session.value.selected_contract || t('AGENT_TOOLS.TEST.NONE'),
    invoices: session.value.invoices,
  });
});

const run = async () => {
  isRunning.value = true;
  try {
    const { data } = await AgentToolsAPI.run({
      tool: toolName.value,
      phone: phone.value,
      reset: newSession.value,
      arguments: argumentValues.value,
    });
    result.value = data.result;
    session.value = data.session;
    newSession.value = false;
    emit('ran');
  } catch (error) {
    useAlert(error?.response?.data?.error || t('AGENT_TOOLS.ERROR'));
  } finally {
    isRunning.value = false;
  }
};
</script>

<template>
  <section class="flex flex-col gap-3">
    <div class="flex items-center gap-2">
      <h3 class="m-0 text-heading-3 text-n-slate-12">
        {{ $t('AGENT_TOOLS.TEST.TITLE') }}
      </h3>
      <HelpTip
        :title="$t('AGENT_TOOLS.TEST.HELP_TITLE')"
        :text="$t('AGENT_TOOLS.TEST.HELP')"
      />
    </div>
    <div class="grid gap-3 sm:grid-cols-2">
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('AGENT_TOOLS.TEST.TOOL') }}
        <select v-model="toolName" class="!mb-0">
          <option v-for="tool in tools" :key="tool.name" :value="tool.name">
            {{ tool.name }}
          </option>
        </select>
      </label>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('AGENT_TOOLS.TEST.PHONE') }}
        <input v-model="phone" type="tel" class="!mb-0" />
      </label>
      <label
        v-for="name in parameterNames"
        :key="name"
        class="flex flex-col gap-1 text-label-small text-n-slate-11"
      >
        {{ name }}
        <input v-model="argumentValues[name]" type="text" class="!mb-0" />
        <span>{{ selectedTool.parameters.properties[name].description }}</span>
      </label>
    </div>
    <div class="flex flex-wrap items-center gap-3">
      <label class="flex items-center gap-2 text-label-small text-n-slate-11">
        <input v-model="newSession" type="checkbox" class="!mb-0" />
        {{ $t('AGENT_TOOLS.TEST.NEW_SESSION') }}
      </label>
      <Button
        :label="$t('AGENT_TOOLS.TEST.RUN')"
        icon="i-lucide-play"
        :is-loading="isRunning"
        :disabled="!toolName"
        sm
        @click="run"
      />
    </div>
    <p v-if="sessionText" class="m-0 text-label-small text-n-slate-11">
      {{ sessionText }}
    </p>
    <div v-if="result" class="flex flex-col gap-2">
      <span class="text-label-small text-n-slate-11">
        {{ $t('AGENT_TOOLS.TEST.RESULT') }}
      </span>
      <pre
        class="m-0 p-3 max-h-96 overflow-auto rounded-lg bg-n-alpha-2 text-label-small text-n-slate-12 whitespace-pre-wrap break-words"
        >{{ resultText }}</pre
      >
      <template v-if="sent.length">
        <span class="text-label-small text-n-slate-11">
          {{ $t('AGENT_TOOLS.TEST.SENT') }}
        </span>
        <p
          v-for="(text, index) in sent"
          :key="index"
          class="m-0 px-3 py-2 rounded-lg bg-n-alpha-2 text-label-small text-n-slate-12 whitespace-pre-wrap"
        >
          {{ text }}
        </p>
      </template>
    </div>
  </section>
</template>
