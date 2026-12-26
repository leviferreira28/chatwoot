<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import AiAgentsAPI from 'dashboard/api/aiAgents';
import AgentToolsAPI from 'dashboard/api/agentTools';
import CredentialsAPI from 'dashboard/api/credentials';
import ServiceReasonsAPI from 'dashboard/api/serviceReasons';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import FiltersDialog from './FiltersDialog.vue';
import AgentEditor from './AgentEditor.vue';
import TemplateSetup from './TemplateSetup.vue';
import ModelUsage from './ModelUsage.vue';
import TabBar from 'dashboard/components-next/tabbar/TabBar.vue';
import { usageLevel, usageRate } from './modelUsage';
import { channelChanges } from './channelChoice';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// "Agentes": one card per agent, with the channels whose first message it takes; each opens
// in its own window to edit it, channels included.
const AI_PROVIDERS = [
  'openai',
  'groq',
  'anthropic',
  'gemini',
  'deepseek',
  'openai_compatible',
];

const { t } = useI18n();

const agents = ref([]);
const channels = ref([]);
const tools = ref([]);
const credentials = ref([]);
const reasons = ref([]);
const editing = ref(null);
// { template key => version }: an agent on an older version gets "Atualização do modelo disponível"
const templateVersions = ref({});
const startUpdate = ref(false);
const hasTemplateUpdate = agent => {
  const version = templateVersions.value[agent.template_key];
  return Boolean(version) && version !== agent.template_version;
};
const openTemplateUpdate = agent => {
  startUpdate.value = true;
  editing.value = agent;
};
const filtersDialog = ref(null);
const editorDialog = ref(null);
const templateSetup = ref(null);
// "Agentes" or "Uso do modelo reserva"; a card's badge opens the second on its agent
const activeTab = ref(0);
const usageAgent = ref('');
const todayUsage = ref([]);
const tabs = computed(() => [
  { label: t('AI_AGENTS.TAB_AGENTS') },
  { label: t('AI_AGENTS.TAB_USAGE') },
]);

const usageOf = agent => todayUsage.value.find(row => row.name === agent.name);

const loadTodayUsage = async () => {
  try {
    const { data } = await AiAgentsAPI.modelUsage('today');
    todayUsage.value = data.agents;
  } catch (error) {
    todayUsage.value = [];
  }
};

const openUsage = agent => {
  usageAgent.value = agent.name;
  activeTab.value = 1;
};
const isLoading = ref(false);
const isSaving = ref(false);

// New, from a template or saved: the agent opens in its own window, closed only by
// Cancelar or after saving, so a click outside doesn't lose a long prompt
watch(editing, (agent, previous) => {
  if (agent && !previous) editorDialog.value.open();
  if (!agent && previous) {
    editorDialog.value.close();
    startUpdate.value = false;
  }
});
const channelNames = agent =>
  channels.value
    .filter(channel => channel.ai_agent_id === agent.id)
    .map(channel => channel.name)
    .join(', ');
// Channels where an AI agent and an Agent Bot both answer
const botConflicts = computed(() =>
  channels.value.filter(channel => channel.ai_agent_id && channel.agent_bot)
);
const editorTitle = computed(() =>
  editing.value?.id
    ? t('AI_AGENTS.EDIT_TITLE', { name: editing.value.name })
    : t('AI_AGENTS.NEW')
);

const errorOf = error =>
  error?.response?.data?.message ||
  error?.response?.data?.error ||
  t('AI_AGENTS.ERROR');

const load = async () => {
  const { data } = await AiAgentsAPI.get();
  agents.value = data.payload;
  channels.value = data.channels;
  templateVersions.value = data.template_versions || {};
};

const loadOptions = async () => {
  const [toolsResponse, credentialsResponse, reasonsResponse] =
    await Promise.all([
      AgentToolsAPI.get(),
      CredentialsAPI.get(),
      ServiceReasonsAPI.get(),
    ]);
  tools.value = toolsResponse.data.tools;
  credentials.value = credentialsResponse.data.payload.filter(credential =>
    AI_PROVIDERS.includes(credential.provider)
  );
  reasons.value = reasonsResponse.data.payload.filter(reason => reason.active);
};

// "Novo agente": from scratch, or from a template filled with the company's data, opened
// in the editor to review and save
const fromTemplate = agent => {
  editing.value = { ...agent, active: true };
};

// The agent, then the channels it takes or leaves; turning the AI on in a channel is
// confirmed first, as it starts answering customers there
const save = async (values, channelIds) => {
  const { turnedOn } = channelChanges({
    channels: channels.value,
    agentId: editing.value.id,
    selectedIds: channelIds,
  });
  if (
    turnedOn.length &&
    // eslint-disable-next-line no-alert
    !window.confirm(
      t('AI_AGENTS.CHANNELS.CONFIRM_ON', { names: turnedOn.join(', ') })
    )
  )
    return;

  isSaving.value = true;
  try {
    const { data } = editing.value.id
      ? await AiAgentsAPI.update(editing.value.id, { ai_agent: values })
      : await AiAgentsAPI.create({ ai_agent: values });
    const { assignments } = channelChanges({
      channels: channels.value,
      agentId: data.id,
      selectedIds: channelIds,
    });
    if (assignments.length) await AiAgentsAPI.saveChannels(assignments);
    editing.value = null;
    useAlert(t('AI_AGENTS.SAVED'));
    await load();
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    isSaving.value = false;
  }
};

const remove = async agent => {
  // eslint-disable-next-line no-alert
  if (!window.confirm(t('AI_AGENTS.DELETE_CONFIRM', { name: agent.name })))
    return;
  try {
    await AiAgentsAPI.delete(agent.id);
    await load();
  } catch (error) {
    useAlert(errorOf(error));
  }
};

onMounted(async () => {
  loadTodayUsage();
  isLoading.value = true;
  try {
    await Promise.all([load(), loadOptions()]);
  } finally {
    isLoading.value = false;
  }
});
</script>

<template>
  <SettingsLayout :is-loading="isLoading" :no-records-found="false">
    <template #header>
      <BaseSettingsHeader
        :title="$t('AI_AGENTS.TITLE')"
        :description="$t('AI_AGENTS.DESCRIPTION')"
      >
        <template #actions>
          <HelpTip
            :title="$t('AI_AGENTS.HELP_TITLE')"
            :text="$t('AI_AGENTS.HELP')"
          />
          <Button
            :label="$t('AI_AGENTS.FILTERS.BUTTON')"
            icon="i-lucide-filter"
            slate
            faded
            @click="filtersDialog.open()"
          />
          <Button
            :label="$t('AI_AGENTS.NEW')"
            icon="i-lucide-plus"
            @click="templateSetup.open()"
          />
        </template>
      </BaseSettingsHeader>
    </template>
    <template #body>
      <div class="flex flex-col gap-4">
        <TabBar
          :tabs="tabs"
          :initial-active-tab="activeTab"
          @tab-changed="tab => (activeTab = tabs.indexOf(tab))"
        />
        <ModelUsage
          v-if="activeTab === 1"
          v-model:agent="usageAgent"
          :agent-names="agents.map(agent => agent.name)"
        />
        <p
          v-for="channel in botConflicts"
          :key="channel.inbox_id"
          class="flex items-start gap-2 mb-0 px-3 py-2 rounded-lg bg-n-ruby-2 text-label-small text-n-ruby-11"
        >
          <span class="i-lucide-triangle-alert size-4 shrink-0 mt-px" />
          {{
            $t('AI_AGENTS.CHANNELS.AGENT_BOT_WARNING', {
              channel: channel.name,
              bot: channel.agent_bot,
            })
          }}
        </p>
        <TemplateSetup
          ref="templateSetup"
          @blank="editing = {}"
          @done="fromTemplate"
        />

        <FiltersDialog ref="filtersDialog" :channels="channels" />

        <Dialog
          ref="editorDialog"
          :title="editorTitle"
          :show-cancel-button="false"
          :show-confirm-button="false"
          disable-close
          width="5xl"
          overflow-y-auto
        >
          <AgentEditor
            v-if="editing"
            :agent="editing"
            :tools="tools"
            :credentials="credentials"
            :reasons="reasons"
            :channels="channels"
            :agents="agents"
            :is-saving="isSaving"
            :template-versions="templateVersions"
            :start-update="startUpdate"
            @save="save"
            @cancel="editing = null"
          />
        </Dialog>

        <p
          v-if="activeTab === 0 && !agents.length"
          class="text-body-main text-n-slate-11"
        >
          {{ $t('AI_AGENTS.EMPTY') }}
        </p>

        <template
          v-for="agent in activeTab === 0 ? agents : []"
          :key="agent.id"
        >
          <div
            class="flex items-start gap-3 p-4 rounded-xl outline outline-1 outline-n-weak bg-n-solid-1"
            :class="{ 'opacity-60': !agent.active }"
          >
            <span class="mt-0.5 size-5 i-lucide-bot text-n-slate-11" />
            <div class="flex flex-col flex-1 min-w-0 gap-1">
              <div class="flex flex-wrap items-center gap-2">
                <span class="text-heading-3 text-n-slate-12">
                  {{ agent.name }}
                </span>
                <code
                  class="px-1.5 py-0.5 rounded-md text-label-small bg-n-alpha-2 text-n-slate-11"
                >
                  {{ agent.role }}
                </code>
                <span
                  v-if="!agent.active"
                  class="px-1.5 py-0.5 rounded-md text-label-small bg-n-alpha-2 text-n-slate-11"
                >
                  {{ $t('AI_AGENTS.INACTIVE') }}
                </span>
                <button
                  v-if="hasTemplateUpdate(agent)"
                  type="button"
                  class="px-1.5 py-0.5 rounded-md text-label-small bg-n-blue-3 text-n-blue-11"
                  @click="openTemplateUpdate(agent)"
                >
                  {{ $t('AI_AGENTS.SETUP.UPDATE_AVAILABLE') }}
                </button>
                <button
                  v-if="usageLevel(usageOf(agent))"
                  type="button"
                  class="px-1.5 py-0.5 rounded-md text-label-small"
                  :class="
                    usageLevel(usageOf(agent)) === 'alert'
                      ? 'bg-n-ruby-3 text-n-ruby-11'
                      : 'bg-n-amber-3 text-n-amber-11'
                  "
                  @click="openUsage(agent)"
                >
                  {{
                    $t('AI_AGENTS.USAGE.BADGE', {
                      rate: usageRate(usageOf(agent)),
                    })
                  }}
                </button>
              </div>
              <span
                v-if="agent.handoff_description"
                class="text-body-main text-n-slate-11 truncate"
              >
                {{ agent.handoff_description }}
              </span>
              <span class="text-label-small text-n-slate-11">
                {{
                  $t('AI_AGENTS.CARD_LINE', {
                    model:
                      agent.model ||
                      agent.credential_name ||
                      $t('AI_AGENTS.NO_MODEL'),
                    tools: agent.tools.length,
                  })
                }}
              </span>
              <span class="text-label-small text-n-slate-11">
                {{
                  channelNames(agent)
                    ? $t('AI_AGENTS.CHANNELS.ANSWERS', {
                        names: channelNames(agent),
                      })
                    : $t('AI_AGENTS.CHANNELS.BY_TRANSFER')
                }}
              </span>
            </div>
            <div class="flex gap-1">
              <Button
                icon="i-lucide-pencil"
                variant="ghost"
                color="slate"
                size="sm"
                @click="editing = agent"
              />
              <Button
                icon="i-lucide-trash-2"
                variant="ghost"
                color="ruby"
                size="sm"
                @click="remove(agent)"
              />
            </div>
          </div>
        </template>
      </div>
    </template>
  </SettingsLayout>
</template>
