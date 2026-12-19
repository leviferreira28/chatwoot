<script setup>
import { computed, ref, watch } from 'vue';
import AiAgentsAPI from 'dashboard/api/aiAgents';
import CredentialsAPI from 'dashboard/api/credentials';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import { sectionsFor } from '../agentTools/toolGroups';

// The card of one agent, opened in place as a step-by-step (Identidade → Prompt → Ferramentas →
// Modelo → Prévia, saved only at the end): who it is, its prompt and internal base, the tools
// it may call, the AI model it answers with, and the preview of the prompt it would receive
// (the system block every agent shares + its own texts + the knowledge items of its role).
const props = defineProps({
  agent: { type: Object, required: true },
  tools: { type: Array, required: true },
  credentials: { type: Array, required: true },
  reasons: { type: Array, required: true },
  isSaving: { type: Boolean, default: false },
});

const emit = defineEmits(['save', 'cancel']);

const TABS = ['identity', 'prompt', 'tools', 'model', 'preview'];
const MAX_FALLBACKS = 3;
// The context variables the prompt and the internal base may use (AiAgents::PromptBuilder)
const VARIABLES = [
  'agentes_disponiveis',
  'protocolo',
  'telefone',
  'nome_whatsapp',
  'data_hora',
  'empresa',
  'agente',
  'agente_triagem',
  'agente_suporte',
  'agente_comercial',
  'cliente',
  'contrato',
];
const AGENTS_VARIABLE = '{{agentes_disponiveis}}';

const tab = ref('identity');
const promptField = ref(null);
const internalBaseField = ref(null);
const lastField = ref('prompt');
const form = ref({});
const preview = ref(null);
const isPreviewing = ref(false);
// The models of each credential, loaded once each
const modelsByCredential = ref({});

watch(
  () => props.agent,
  agent => {
    form.value = {
      name: agent.name || '',
      role: agent.role || '',
      handoff_description: agent.handoff_description || '',
      prompt: agent.prompt || '',
      internal_base: agent.internal_base || '',
      // A saved agent or a template brings its tools; a blank new agent starts with all
      tools: agent.tools
        ? [...agent.tools]
        : props.tools.map(tool => tool.name),
      credential_id: agent.credential_id || '',
      model: agent.model || '',
      fallbacks: (agent.fallbacks || []).map(item => ({ ...item })),
      default_reason_id: agent.default_reason_id || '',
      active: agent.active !== false,
    };
    preview.value = null;
  },
  { immediate: true }
);

const stepIndex = computed(() => TABS.indexOf(tab.value));
const isLastStep = computed(() => stepIndex.value === TABS.length - 1);
// The name and the role are needed before going on
const identityReady = computed(
  () => form.value.name.trim() !== '' && form.value.role.trim() !== ''
);
// A new agent goes forward step by step; a saved one can jump to any step
const canOpen = index =>
  index <= stepIndex.value || (identityReady.value && Boolean(props.agent.id));

const payload = () => ({
  ...form.value,
  credential_id: form.value.credential_id || null,
  default_reason_id: form.value.default_reason_id || null,
  fallbacks: form.value.fallbacks.filter(item => item.credential_id),
});

// Tools by integration, then by subject, as on the Tools screen
const toolGroups = computed(() => {
  const integrations = [...new Set(props.tools.map(tool => tool.integration))];
  return integrations.map(integration => ({
    integration,
    sections: sectionsFor(
      integration,
      props.tools.filter(tool => tool.integration === integration)
    ),
  }));
});

const hasTool = name => form.value.tools.includes(name);
const toggleTool = name => {
  form.value.tools = hasTool(name)
    ? form.value.tools.filter(item => item !== name)
    : [...form.value.tools, name];
};
const allOn = section => section.tools.every(tool => hasTool(tool.name));
const toggleSection = section => {
  const names = section.tools.map(tool => tool.name);
  form.value.tools = allOn(section)
    ? form.value.tools.filter(name => !names.includes(name))
    : [...new Set([...form.value.tools, ...names])];
};

const loadModels = async credentialId => {
  if (!credentialId || modelsByCredential.value[credentialId]) return;
  modelsByCredential.value[credentialId] = [];
  try {
    const { data } = await CredentialsAPI.models(credentialId);
    modelsByCredential.value[credentialId] = data.payload
      .filter(model => model.kind === 'text')
      .map(model => model.id);
  } catch {
    modelsByCredential.value[credentialId] = [];
  }
};
const modelsOf = credentialId => modelsByCredential.value[credentialId] || [];

watch(
  () => [
    form.value.credential_id,
    ...form.value.fallbacks.map(item => item.credential_id),
  ],
  ids => ids.forEach(loadModels),
  { immediate: true }
);

const addFallback = () => {
  form.value.fallbacks.push({ credential_id: '', model: '' });
};
const removeFallback = index => {
  form.value.fallbacks.splice(index, 1);
};
const moveFallback = (index, step) => {
  const list = form.value.fallbacks;
  const [item] = list.splice(index, 1);
  list.splice(index + step, 0, item);
};

const loadPreview = async () => {
  isPreviewing.value = true;
  try {
    const { data } = await AiAgentsAPI.preview(payload(), props.agent.id);
    preview.value = data;
  } finally {
    isPreviewing.value = false;
  }
};

const goTo = index => {
  tab.value = TABS[index];
  if (tab.value === 'preview') loadPreview();
};
const next = () => goTo(stepIndex.value + 1);
const back = () => goTo(stepIndex.value - 1);

const tokenOf = name => `{{${name}}}`;

// Puts the variable where the cursor is, in the last text field used
const insertVariable = name => {
  const field = lastField.value;
  const element =
    field === 'prompt' ? promptField.value : internalBaseField.value;
  const token = tokenOf(name);
  const text = form.value[field];
  const start = element?.selectionStart ?? text.length;
  const end = element?.selectionEnd ?? text.length;
  form.value[field] = text.slice(0, start) + token + text.slice(end);
};

// Parts a template asks to review: «TROCAR: ...»
const MARKER = /«[^»]*»/g;
const markers = computed(() => [
  ...(form.value.prompt.match(MARKER) || []),
  ...(form.value.internal_base.match(MARKER) || []),
]);

const hasAgentsVariable = computed(() =>
  form.value.prompt.includes(AGENTS_VARIABLE)
);
</script>

<template>
  <section
    class="flex flex-col gap-4 p-4 rounded-xl outline outline-1 outline-n-brand bg-n-solid-1"
  >
    <div
      v-if="markers.length"
      class="flex flex-col gap-1 px-3 py-2 rounded-lg bg-n-amber-3 text-n-amber-11 text-label-small"
    >
      <strong>
        {{ $t('AI_AGENTS.TEMPLATES.MARKERS', { count: markers.length }) }}
      </strong>
      <span v-for="(marker, index) in markers.slice(0, 5)" :key="index">
        {{ marker }}
      </span>
    </div>

    <ol class="flex flex-wrap items-center gap-2 m-0 p-0 list-none">
      <li
        v-for="(key, index) in TABS"
        :key="key"
        class="flex items-center gap-2"
      >
        <button
          type="button"
          class="flex items-center gap-2 px-2 py-1 rounded-lg text-label disabled:opacity-50"
          :class="
            index === stepIndex
              ? 'bg-n-brand/10 text-n-blue-11'
              : 'text-n-slate-11 hover:bg-n-alpha-2'
          "
          :disabled="!canOpen(index)"
          @click="goTo(index)"
        >
          <span
            class="grid place-content-center rounded-full size-6 text-label-small"
            :class="
              index < stepIndex
                ? 'bg-n-teal-9 text-white'
                : index === stepIndex
                  ? 'bg-n-brand text-white'
                  : 'bg-n-alpha-2 text-n-slate-11'
            "
          >
            <span v-if="index < stepIndex" class="i-lucide-check size-3.5" />
            <template v-else>{{ index + 1 }}</template>
          </span>
          {{ $t(`AI_AGENTS.TABS.${key}`) }}
        </button>
        <span
          v-if="index < TABS.length - 1"
          class="i-lucide-chevron-right size-4 text-n-slate-9"
        />
      </li>
    </ol>

    <div v-if="tab === 'identity'" class="flex flex-col gap-3">
      <div class="grid gap-3 sm:grid-cols-2">
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('AI_AGENTS.FORM.NAME') }}
          <input v-model="form.name" class="!mb-0" />
          <span>{{ $t('AI_AGENTS.FORM.NAME_HINT') }}</span>
        </label>
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('AI_AGENTS.FORM.ROLE') }}
          <input v-model.trim="form.role" class="!mb-0 font-mono" />
          <span>{{ $t('AI_AGENTS.FORM.ROLE_HINT') }}</span>
        </label>
      </div>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('AI_AGENTS.FORM.HANDOFF') }}
        <textarea v-model="form.handoff_description" rows="2" class="!mb-0" />
        <span>{{ $t('AI_AGENTS.FORM.HANDOFF_HINT') }}</span>
      </label>
      <label class="flex items-center gap-2 text-body-main text-n-slate-12">
        <Switch v-model="form.active" />
        {{ $t('AI_AGENTS.FORM.ACTIVE') }}
      </label>
    </div>

    <div v-else-if="tab === 'prompt'" class="flex flex-col gap-3">
      <div class="flex flex-col gap-1">
        <span class="text-label-small text-n-slate-11">
          {{ $t('AI_AGENTS.FORM.VARIABLES') }}
        </span>
        <div class="flex flex-wrap gap-1">
          <button
            v-for="variable in VARIABLES"
            :key="variable"
            v-tooltip.top="$t(`AI_AGENTS.VARIABLES.${variable}`)"
            type="button"
            class="px-1.5 py-0.5 rounded-md font-mono text-label-small bg-n-alpha-2 text-n-slate-12 hover:bg-n-alpha-3"
            @click="insertVariable(variable)"
          >
            {{ tokenOf(variable) }}
          </button>
        </div>
      </div>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('AI_AGENTS.FORM.PROMPT') }}
        <textarea
          ref="promptField"
          v-model="form.prompt"
          rows="22"
          class="!mb-0 font-mono text-xs"
          @focus="lastField = 'prompt'"
        />
        <span>
          {{
            hasAgentsVariable
              ? $t('AI_AGENTS.FORM.PROMPT_HINT_VARIABLE')
              : $t('AI_AGENTS.FORM.PROMPT_HINT', { variable: AGENTS_VARIABLE })
          }}
        </span>
      </label>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('AI_AGENTS.FORM.INTERNAL_BASE') }}
        <textarea
          ref="internalBaseField"
          v-model="form.internal_base"
          rows="14"
          class="!mb-0 font-mono text-xs"
          @focus="lastField = 'internal_base'"
        />
        <span>{{ $t('AI_AGENTS.FORM.INTERNAL_BASE_HINT') }}</span>
      </label>
    </div>

    <div v-else-if="tab === 'tools'" class="flex flex-col gap-4">
      <span class="text-label-small text-n-slate-11">
        {{
          $t('AI_AGENTS.FORM.TOOLS_COUNT', {
            on: form.tools.length,
            total: tools.length,
          })
        }}
      </span>
      <div
        v-for="group in toolGroups"
        :key="group.integration"
        class="flex flex-col gap-3"
      >
        <span class="text-heading-3 text-n-slate-12">
          {{ $t(`AGENT_TOOLS.INTEGRATION.${group.integration}`) }}
        </span>
        <div
          v-for="section in group.sections"
          :key="section.key"
          class="flex flex-col gap-1 p-3 rounded-lg bg-n-alpha-1"
        >
          <label class="flex items-center gap-2 text-label text-n-slate-12">
            <input
              type="checkbox"
              :checked="allOn(section)"
              @change="toggleSection(section)"
            />
            {{ $t(`AGENT_TOOLS.SECTIONS.${section.key}`) }}
          </label>
          <label
            v-for="tool in section.tools"
            :key="tool.name"
            class="flex items-start gap-2 ps-5 text-label-small text-n-slate-11"
          >
            <input
              type="checkbox"
              class="mt-0.5"
              :checked="hasTool(tool.name)"
              @change="toggleTool(tool.name)"
            />
            <span>
              <code class="text-n-slate-12">{{ tool.name }}</code>
              · {{ tool.description }}
            </span>
          </label>
        </div>
      </div>
    </div>

    <div v-else-if="tab === 'model'" class="flex flex-col gap-4">
      <div class="flex flex-col gap-2">
        <span class="text-label text-n-slate-12">
          {{ $t('AI_AGENTS.FORM.MAIN') }}
        </span>
        <div class="grid gap-3 sm:grid-cols-2">
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('AI_AGENTS.FORM.CREDENTIAL') }}
            <select v-model="form.credential_id" class="!mb-0">
              <option value="">{{ $t('AI_AGENTS.FORM.NO_CREDENTIAL') }}</option>
              <option
                v-for="credential in credentials"
                :key="credential.id"
                :value="credential.id"
              >
                {{ credential.name }} ({{ credential.provider }})
              </option>
            </select>
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('AI_AGENTS.FORM.MODEL') }}
            <input
              v-model.trim="form.model"
              :list="`ai-agent-models-${form.credential_id}`"
              class="!mb-0 font-mono"
            />
          </label>
        </div>
        <span class="text-label-small text-n-slate-11">
          {{ $t('AI_AGENTS.FORM.CREDENTIAL_HINT') }}
        </span>
      </div>

      <div class="flex flex-col gap-2">
        <span class="text-label text-n-slate-12">
          {{ $t('AI_AGENTS.FORM.FALLBACKS') }}
        </span>
        <span class="text-label-small text-n-slate-11">
          {{ $t('AI_AGENTS.FORM.FALLBACKS_HINT') }}
        </span>
        <div
          v-for="(fallback, index) in form.fallbacks"
          :key="index"
          class="flex items-end gap-2 p-2 rounded-lg bg-n-alpha-1"
        >
          <span class="pb-2 text-label text-n-slate-11">{{ index + 1 }}.</span>
          <label
            class="flex flex-col flex-1 gap-1 text-label-small text-n-slate-11"
          >
            {{ $t('AI_AGENTS.FORM.CREDENTIAL') }}
            <select v-model="fallback.credential_id" class="!mb-0">
              <option value="">{{ $t('AI_AGENTS.FORM.NO_CREDENTIAL') }}</option>
              <option
                v-for="credential in credentials"
                :key="credential.id"
                :value="credential.id"
              >
                {{ credential.name }} ({{ credential.provider }})
              </option>
            </select>
          </label>
          <label
            class="flex flex-col flex-1 gap-1 text-label-small text-n-slate-11"
          >
            {{ $t('AI_AGENTS.FORM.MODEL') }}
            <input
              v-model.trim="fallback.model"
              :list="`ai-agent-models-${fallback.credential_id}`"
              class="!mb-0 font-mono"
            />
          </label>
          <Button
            icon="i-lucide-arrow-up"
            slate
            ghost
            xs
            :disabled="index === 0"
            @click="moveFallback(index, -1)"
          />
          <Button
            icon="i-lucide-arrow-down"
            slate
            ghost
            xs
            :disabled="index === form.fallbacks.length - 1"
            @click="moveFallback(index, 1)"
          />
          <Button
            icon="i-lucide-trash-2"
            ruby
            ghost
            xs
            @click="removeFallback(index)"
          />
        </div>
        <div>
          <Button
            v-if="form.fallbacks.length < MAX_FALLBACKS"
            :label="$t('AI_AGENTS.FORM.ADD_FALLBACK')"
            icon="i-lucide-plus"
            slate
            faded
            xs
            @click="addFallback"
          />
        </div>
      </div>

      <datalist
        v-for="credentialId in Object.keys(modelsByCredential)"
        :id="`ai-agent-models-${credentialId}`"
        :key="credentialId"
      >
        <option
          v-for="model in modelsOf(credentialId)"
          :key="model"
          :value="model"
        />
      </datalist>

      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('AI_AGENTS.FORM.DEFAULT_REASON') }}
        <select v-model="form.default_reason_id" class="!mb-0">
          <option value="">{{ $t('AI_AGENTS.FORM.NO_REASON') }}</option>
          <option v-for="reason in reasons" :key="reason.id" :value="reason.id">
            {{ reason.name }}
          </option>
        </select>
        <span>{{ $t('AI_AGENTS.FORM.DEFAULT_REASON_HINT') }}</span>
      </label>
    </div>

    <div v-else class="flex flex-col gap-3">
      <div class="flex flex-wrap items-center gap-3">
        <span v-if="preview" class="text-label text-n-slate-12">
          {{ $t('AI_AGENTS.PREVIEW.TOKENS', { count: preview.tokens }) }}
        </span>
        <Button
          :label="$t('AI_AGENTS.PREVIEW.REFRESH')"
          icon="i-lucide-refresh-cw"
          :is-loading="isPreviewing"
          slate
          faded
          xs
          @click="loadPreview"
        />
      </div>
      <div
        v-if="preview"
        class="grid gap-2 sm:grid-cols-2 text-label-small text-n-slate-11"
      >
        <span>
          <strong>{{ $t('AI_AGENTS.PREVIEW.ALWAYS') }}:</strong>
          {{ preview.knowledge.always.join(', ') || '—' }}
        </span>
        <span>
          <strong>{{ $t('AI_AGENTS.PREVIEW.SEARCH') }}:</strong>
          {{ preview.knowledge.search.join(', ') || '—' }}
        </span>
      </div>
      <pre
        v-if="preview"
        class="p-3 overflow-auto rounded-lg max-h-[32rem] bg-n-alpha-2 text-xs text-n-slate-12 whitespace-pre-wrap"
        >{{ preview.prompt }}</pre
      >
    </div>

    <div class="flex flex-wrap items-center gap-2 pt-3 border-t border-n-weak">
      <Button
        :label="$t('AI_AGENTS.FORM.CANCEL')"
        slate
        ghost
        @click="emit('cancel')"
      />
      <span class="flex-1" />
      <Button
        v-if="stepIndex > 0"
        :label="$t('AI_AGENTS.FORM.BACK')"
        icon="i-lucide-arrow-left"
        slate
        faded
        @click="back"
      />
      <Button
        v-if="!isLastStep"
        :label="$t('AI_AGENTS.FORM.NEXT')"
        trailing-icon
        icon="i-lucide-arrow-right"
        :disabled="!identityReady"
        @click="next"
      />
      <Button
        v-else
        :label="$t('AI_AGENTS.FORM.SAVE')"
        icon="i-lucide-check"
        :is-loading="isSaving"
        @click="emit('save', payload())"
      />
    </div>
  </section>
</template>
