<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import AgentToolsAPI from 'dashboard/api/agentTools';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import TabBar from 'dashboard/components-next/tabbar/TabBar.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import ToolRulesForm from './ToolRulesForm.vue';
import ToolTestBench from './ToolTestBench.vue';
import ToolRunsReport from './ToolRunsReport.vue';
import ToolSection from './ToolSection.vue';
import { GENERAL_RULES, sectionsFor } from './toolGroups';

// "Ferramentas": the rules every tool follows, then one tab per integration (HubSoft,
// ZapSign...). Each tab has three views: its tools in sections by subject (each with the
// rules that affect them), a test bench and the report of the tools' calls (Execuções).
const VIEWS = ['tools', 'test', 'log'];
const { t } = useI18n();

const tools = ref([]);
const config = ref({});
const limits = ref({});
const googleMapsKeySaved = ref(false);
// The signers working on the account (ZapSign, KzSign), for gerar_contrato
const contractSigners = ref([]);
const isLoading = ref(false);
const isSaving = ref(false);
const view = ref('tools');
const testTool = ref('');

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

const sections = computed(() =>
  sectionsFor(
    activeIntegration.value || integrations.value[0],
    integrationTools.value
  )
);

const changeIntegration = tab => {
  activeIntegration.value = tab.key;
  view.value = 'tools';
};

const openTest = name => {
  testTool.value = name;
  view.value = 'test';
};

const errorOf = error =>
  error?.response?.data?.message ||
  error?.response?.data?.error ||
  t('AGENT_TOOLS.ERROR');

const apply = data => {
  tools.value = data.tools;
  config.value = data.config;
  limits.value = data.limits;
  googleMapsKeySaved.value = data.google_maps_key_saved;
  contractSigners.value = data.contract_signers || [];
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
        <section
          class="flex flex-col gap-2 p-4 rounded-xl outline outline-1 outline-n-weak bg-n-solid-1"
        >
          <span class="text-heading-3 text-n-slate-12">
            {{ $t('AGENT_TOOLS.GENERAL_RULES') }}
          </span>
          <ToolRulesForm
            :numbers="GENERAL_RULES"
            :config="config"
            :limits="limits"
            :is-saving="isSaving"
            @save="save"
          />
        </section>

        <div class="flex flex-col gap-4">
          <TabBar
            v-if="tabs.length"
            :tabs="tabs"
            :initial-active-tab="activeTabIndex"
            @tab-changed="changeIntegration"
          />

          <div class="flex gap-2">
            <Button
              v-for="item in VIEWS"
              :key="item"
              :label="$t(`AGENT_TOOLS.VIEWS.${item}`)"
              :variant="view === item ? 'solid' : 'faded'"
              :color="view === item ? 'blue' : 'slate'"
              sm
              @click="view = item"
            />
          </div>

          <template v-if="view === 'tools'">
            <ToolSection
              v-for="section in sections"
              :key="section.key"
              :section="section"
              :config="config"
              :limits="limits"
              :is-saving="isSaving"
              :google-maps-key-saved="googleMapsKeySaved"
              :contract-signers="contractSigners"
              @toggle="toggle"
              @save="save"
              @test="openTest"
            />
          </template>

          <ToolTestBench
            v-else-if="view === 'test'"
            :tools="integrationTools"
            :selected="testTool"
          />

          <ToolRunsReport
            v-else
            :tools="tools"
            :integration="activeIntegration || integrations[0]"
          />
        </div>
      </div>
    </template>
  </SettingsLayout>
</template>
