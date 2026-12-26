<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import AiAgentsAPI from 'dashboard/api/aiAgents';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import { sectionsFor } from '../agentTools/toolGroups';
import ModelWizard from './ModelWizard.vue';
import TemplateSetup from './TemplateSetup.vue';
import TemplateMergeDialog from './TemplateMergeDialog.vue';
import AgentPhoto from './AgentPhoto.vue';
import FollowupSettings from './FollowupSettings.vue';
import { followupOf } from './followupChoice';
import { DEFAULT_REASONING_EFFORT, usesReasoning } from './modelChoice';
import { channelIdsOf } from './channelChoice';

// One agent, in its own window, as a step-by-step (Identidade → Prompt → Ferramentas →
// Modelo → Canais → Retomada → Prévia, saved only at the end): who it is, its prompt and internal base, the tools
// it may call, the AI model it answers with, and the preview of the prompt it would receive
// (the system block every agent shares + its own texts + the knowledge items of its role).
const props = defineProps({
  agent: { type: Object, required: true },
  tools: { type: Array, required: true },
  credentials: { type: Array, required: true },
  reasons: { type: Array, required: true },
  // [{ inbox_id, name, ai_agent_id }] and the agents, for "Hoje: Katia"
  channels: { type: Array, required: true },
  agents: { type: Array, required: true },
  isSaving: { type: Boolean, default: false },
  // { template key => current version }, to tell an agent its template has an update
  templateVersions: { type: Object, default: () => ({}) },
  // Opened from the card's "Atualização do modelo disponível": the update starts right away
  startUpdate: { type: Boolean, default: false },
});

const emit = defineEmits(['save', 'cancel']);

const omit = (object, key) => {
  const copy = { ...object };
  delete copy[key];
  return copy;
};

const TABS = [
  'identity',
  'prompt',
  'tools',
  'model',
  'channels',
  'followup',
  'preview',
];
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
  'vencimentos',
];
const AGENTS_VARIABLE = '{{agentes_disponiveis}}';

const tab = ref('identity');
const promptField = ref(null);
const internalBaseField = ref(null);
const lastField = ref('prompt');
const form = ref({});
const preview = ref(null);
const isPreviewing = ref(false);
const modelWizard = ref(null);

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
      reasoning_effort: agent.reasoning_effort || DEFAULT_REASONING_EFFORT,
      fallbacks: (agent.fallbacks || []).map(item => ({ ...item })),
      default_reason_id: agent.default_reason_id || '',
      active: agent.active !== false,
      channel_ids: channelIdsOf(props.channels, agent.id),
      followup: followupOf(agent),
      template_key: agent.template_key || null,
      template_values: agent.template_values || {},
      template_version: agent.template_version || null,
      template_snapshot: agent.template_snapshot || {},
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
  ...omit(form.value, 'channel_ids'),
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

const credentialOf = id => props.credentials.find(item => item.id === id);
const credentialName = id => credentialOf(id)?.name || '';
// The order the agent tries: the main model, then each fallback
const modelOrder = computed(() =>
  [
    { credential_id: form.value.credential_id, model: form.value.model },
    ...form.value.fallbacks,
  ].filter(item => item.credential_id)
);

const openModelWizard = () => {
  modelWizard.value.open(form.value);
};
const applyModel = choice => {
  form.value = { ...form.value, ...choice };
};

const hasChannel = id => form.value.channel_ids.includes(id);
const toggleChannel = id => {
  form.value.channel_ids = hasChannel(id)
    ? form.value.channel_ids.filter(item => item !== id)
    : [...form.value.channel_ids, id];
};
// The agent that answers a channel today, when it is another one
const ownerOf = channel =>
  channel.ai_agent_id && channel.ai_agent_id !== props.agent.id
    ? props.agents.find(item => item.id === channel.ai_agent_id)?.name
    : '';
// Why a channel cannot be turned on here: another agent answers it (turned off there first),
// or it is the transport of a hybrid channel (the AI goes on the hybrid one). One already
// on this agent can always be turned off.
const lockOf = channel => {
  if (hasChannel(channel.inbox_id)) return null;
  if (channel.transport_for) {
    return {
      key: 'AI_AGENTS.CHANNELS.LOCK_TRANSPORT',
      params: { hybrid: channel.transport_for },
    };
  }
  const owner = ownerOf(channel);
  return owner
    ? { key: 'AI_AGENTS.CHANNELS.LOCK_TAKEN', params: { name: owner } }
    : null;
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

// "Atualizar pelo modelo" (an agent from a template) or "Vincular a um modelo" (one made before):
// the company's data (editable), then the template merged with the form's texts section by
// section (TemplateMergeDialog); applying fills the form, and nothing is saved until Salvar
const templateSetup = ref(null);
const mergeDialog = ref(null);
const formAgent = () => ({ ...form.value, id: props.agent.id });
const openTemplateUpdate = () => {
  templateSetup.value.openForUpdate(formAgent());
};
const openTemplateLink = () => {
  templateSetup.value.openForLink(formAgent());
};
const reviewMerge = data => {
  mergeDialog.value.open(data);
};
const applyTemplate = texts => {
  form.value = { ...form.value, ...texts };
  preview.value = null;
};
const updateAvailable = computed(() => {
  const version = props.templateVersions[form.value.template_key];
  return Boolean(version) && version !== form.value.template_version;
});

onMounted(() => {
  if (props.startUpdate && props.agent.template_key) openTemplateUpdate();
});

const hasAgentsVariable = computed(() =>
  form.value.prompt.includes(AGENTS_VARIABLE)
);
</script>

<template>
  <section class="flex flex-col gap-4">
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
      <AgentPhoto :agent="agent" :name="form.name" />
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
      <div
        v-if="form.template_key || agent.id"
        class="flex flex-wrap items-center justify-between gap-2 px-3 py-2 rounded-lg"
        :class="updateAvailable ? 'bg-n-blue-2' : 'bg-n-alpha-1'"
      >
        <span class="flex flex-col text-label-small text-n-slate-11">
          <strong v-if="updateAvailable" class="text-n-blue-11">
            {{ $t('AI_AGENTS.SETUP.UPDATE_AVAILABLE') }}
          </strong>
          {{
            form.template_key
              ? $t('AI_AGENTS.SETUP.FROM_TEMPLATE_NOTE')
              : $t('AI_AGENTS.SETUP.LINK_NOTE')
          }}
        </span>
        <Button
          v-if="form.template_key"
          :label="$t('AI_AGENTS.SETUP.UPDATE')"
          icon="i-lucide-refresh-cw"
          :color="updateAvailable ? 'blue' : 'slate'"
          faded
          xs
          @click="openTemplateUpdate"
        />
        <Button
          v-else
          :label="$t('AI_AGENTS.SETUP.LINK')"
          icon="i-lucide-link"
          slate
          faded
          xs
          @click="openTemplateLink"
        />
      </div>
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
          {{ $t('AI_AGENTS.MODEL_WIZARD.ORDER') }}
        </span>
        <ol
          v-if="modelOrder.length"
          class="flex flex-col gap-1 m-0 p-0 list-none"
        >
          <li
            v-for="(item, index) in modelOrder"
            :key="index"
            class="flex flex-wrap items-center gap-2 px-3 py-2 rounded-lg bg-n-alpha-1 text-label"
          >
            <span class="text-n-slate-11">
              {{ $t('AI_AGENTS.FORM.ORDER', { position: index + 1 }) }}
            </span>
            <span class="text-n-slate-12">
              {{ credentialName(item.credential_id) }}
            </span>
            <span class="font-mono text-sm text-n-slate-11">
              {{ item.model }}
            </span>
            <span
              v-if="usesReasoning(credentialOf(item.credential_id))"
              class="px-1.5 rounded bg-n-iris-3 text-n-iris-11 text-label-small"
            >
              {{
                $t('AI_AGENTS.MODEL_WIZARD.REASONING_SUMMARY', {
                  level: $t(
                    `AI_AGENTS.MODEL_WIZARD.REASONING.${form.reasoning_effort}`
                  ),
                })
              }}
            </span>
            <span class="text-label-small text-n-slate-11">
              {{
                index === 0
                  ? $t('AI_AGENTS.FORM.MAIN')
                  : $t('AI_AGENTS.MODEL_WIZARD.FALLBACK')
              }}
            </span>
          </li>
        </ol>
        <span v-else class="text-label-small text-n-amber-11">
          {{ $t('AI_AGENTS.MODEL_WIZARD.NONE') }}
        </span>
        <div>
          <Button
            :label="
              modelOrder.length
                ? $t('AI_AGENTS.MODEL_WIZARD.CHANGE')
                : $t('AI_AGENTS.MODEL_WIZARD.CHOOSE')
            "
            icon="i-lucide-sparkles"
            sm
            @click="openModelWizard"
          />
        </div>
        <ModelWizard
          ref="modelWizard"
          :credentials="credentials"
          @apply="applyModel"
        />
      </div>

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

    <div v-else-if="tab === 'channels'" class="flex flex-col gap-3">
      <span class="text-label-small text-n-slate-11">
        {{ $t('AI_AGENTS.CHANNELS.STEP_HINT') }}
      </span>
      <label
        v-for="channel in channels"
        :key="channel.inbox_id"
        class="flex items-center gap-3 px-3 py-2 rounded-lg bg-n-alpha-1"
      >
        <Switch
          :model-value="hasChannel(channel.inbox_id)"
          :disabled="Boolean(lockOf(channel))"
          @update:model-value="toggleChannel(channel.inbox_id)"
        />
        <span class="flex flex-col flex-1">
          <span class="text-body-main text-n-slate-12">
            {{ channel.name }}
          </span>
          <span
            v-if="lockOf(channel)"
            class="flex items-center gap-1 text-label-small text-n-slate-11"
          >
            <span class="i-lucide-lock size-3 flex-shrink-0" />
            {{ $t(lockOf(channel).key, lockOf(channel).params) }}
          </span>
          <span
            v-if="channel.agent_bot && hasChannel(channel.inbox_id)"
            class="text-label-small text-n-ruby-11"
          >
            {{ $t('AI_AGENTS.CHANNELS.AGENT_BOT', { bot: channel.agent_bot }) }}
          </span>
        </span>
      </label>
      <span v-if="!channels.length" class="text-label-small text-n-slate-11">
        {{ $t('AI_AGENTS.CHANNELS.NONE') }}
      </span>
    </div>

    <FollowupSettings v-else-if="tab === 'followup'" v-model="form.followup" />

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
        @click="emit('save', payload(), form.channel_ids)"
      />
    </div>
    <TemplateSetup ref="templateSetup" @done="reviewMerge" />
    <TemplateMergeDialog ref="mergeDialog" @apply="applyTemplate" />
  </section>
</template>
