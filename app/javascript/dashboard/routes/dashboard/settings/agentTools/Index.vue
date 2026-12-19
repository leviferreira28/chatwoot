<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import AgentToolsAPI from 'dashboard/api/agentTools';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import TabBar from 'dashboard/components-next/tabbar/TabBar.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import ToolRulesForm from './ToolRulesForm.vue';
import ToolTestBench from './ToolTestBench.vue';
import ToolRunsLog from './ToolRunsLog.vue';
import { GENERAL_GROUP, hasRules } from './toolGroups';

// "Ferramentas": the rules every tool follows, then one tab per integration (HubSoft,
// ZapSign...) with its tools and switches, its rules, a test bench and its latest calls.
const { t } = useI18n();

const tools = ref([]);
const config = ref({});
const limits = ref({});
const googleMapsKeySaved = ref(false);
const isLoading = ref(false);
const isSaving = ref(false);
const logRef = ref(null);

const activeIntegration = ref('');

const integrations = computed(() => [
  ...new Set(tools.value.map(tool => tool.integration)),
]);

const tabs = computed(() =>
  integrations.value.map(integration => ({
    key: integration,
    label: t(`AGENT_TOOLS.INTEGRATION.${integration}`),
    count: tools.value.filter(tool => tool.integration === integration).length,
  }))
);

const activeTabIndex = computed(() =>
  Math.max(integrations.value.indexOf(activeIntegration.value), 0)
);

const integrationTools = computed(() =>
  tools.value.filter(
    tool =>
      tool.integration === (activeIntegration.value || integrations.value[0])
  )
);

const integrationToolNames = computed(() =>
  integrationTools.value.map(tool => tool.name)
);

const errorOf = error =>
  error?.response?.data?.message ||
  error?.response?.data?.error ||
  t('AGENT_TOOLS.ERROR');

const apply = data => {
  tools.value = data.tools;
  config.value = data.config;
  limits.value = data.limits;
  googleMapsKeySaved.value = data.google_maps_key_saved;
};

const load = async () => {
  isLoading.value = true;
  try {
    const { data } = await AgentToolsAPI.get();
    apply(data);
  } finally {
    isLoading.value = false;
  }
};

const disabledTools = () =>
  tools.value.filter(tool => !tool.enabled).map(tool => tool.name);

const save = async (newConfig, googleMapsKey) => {
  isSaving.value = true;
  try {
    const { data } = await AgentToolsAPI.saveSettings({
      disabled_tools: disabledTools(),
      config: { ...config.value, ...(newConfig || {}) },
      google_maps_api_key: googleMapsKey || undefined,
    });
    apply(data);
    if (newConfig) useAlert(t('AGENT_TOOLS.SETTINGS.SAVED'));
  } catch (error) {
    useAlert(errorOf(error));
    await load();
  } finally {
    isSaving.value = false;
  }
};

const toggle = (tool, enabled) => {
  tool.enabled = enabled;
  save();
};

onMounted(load);
</script>

<template>
  <SettingsLayout :is-loading="isLoading" :no-records-found="false">
    <template #header>
      <BaseSettingsHeader
        :title="$t('AGENT_TOOLS.TITLE')"
        :description="$t('AGENT_TOOLS.DESCRIPTION')"
      >
        <template #actions>
          <HelpTip
            :title="$t('AGENT_TOOLS.HELP_TITLE')"
            :text="$t('AGENT_TOOLS.HELP')"
          />
        </template>
      </BaseSettingsHeader>
    </template>
    <template #body>
      <div class="flex flex-col gap-6">
        <ToolRulesForm
          :group="GENERAL_GROUP"
          :title="$t('AGENT_TOOLS.GENERAL_RULES')"
          :config="config"
          :limits="limits"
          :is-saving="isSaving"
          @save="save"
        />

        <TabBar
          v-if="tabs.length"
          :tabs="tabs"
          :initial-active-tab="activeTabIndex"
          @tab-changed="tab => (activeIntegration = tab.key)"
        />

        <section class="flex flex-col gap-2">
          <div
            v-for="tool in integrationTools"
            :key="tool.name"
            class="flex items-start gap-3 p-4 rounded-xl outline outline-1 outline-n-weak bg-n-solid-1"
          >
            <div class="flex flex-col flex-1 min-w-0 gap-1">
              <div class="flex flex-wrap items-center gap-2">
                <code class="text-label text-n-slate-12">{{ tool.name }}</code>
                <span
                  class="px-1.5 py-0.5 rounded-md text-label-small"
                  :class="
                    tool.changes_data
                      ? 'bg-n-amber-3 text-n-amber-11'
                      : 'bg-n-alpha-2 text-n-slate-11'
                  "
                >
                  {{
                    tool.changes_data
                      ? $t('AGENT_TOOLS.CHANGES_DATA')
                      : $t('AGENT_TOOLS.READ_ONLY')
                  }}
                </span>
              </div>
              <span class="text-body-main text-n-slate-11">
                {{ tool.description }}
              </span>
              <span class="text-label-small text-n-slate-11">
                <strong>{{ $t('AGENT_TOOLS.RULES') }}:</strong>
                {{ tool.rules }}
              </span>
              <span
                v-if="!tool.available"
                class="text-label-small text-n-ruby-11"
              >
                {{ $t('AGENT_TOOLS.NOT_CONFIGURED') }}
              </span>
            </div>
            <Switch
              :model-value="tool.enabled"
              :disabled="isSaving"
              @update:model-value="toggle(tool, $event)"
            />
          </div>
        </section>

        <ToolRulesForm
          v-if="
            integrationTools.length && hasRules(integrationTools[0].integration)
          "
          :group="integrationTools[0].integration"
          :title="
            $t('AGENT_TOOLS.INTEGRATION_RULES', {
              integration: $t(
                `AGENT_TOOLS.INTEGRATION.${integrationTools[0].integration}`
              ),
            })
          "
          :config="config"
          :limits="limits"
          :is-saving="isSaving"
          :google-maps-key-saved="googleMapsKeySaved"
          @save="save"
        />

        <ToolTestBench :tools="integrationTools" @ran="logRef?.load()" />

        <ToolRunsLog ref="logRef" :tool-names="integrationToolNames" />
      </div>
    </template>
  </SettingsLayout>
</template>
