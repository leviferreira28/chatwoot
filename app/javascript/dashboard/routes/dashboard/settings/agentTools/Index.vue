<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import AgentToolsAPI from 'dashboard/api/agentTools';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import ToolRulesForm from './ToolRulesForm.vue';
import ToolTestBench from './ToolTestBench.vue';
import ToolRunsLog from './ToolRunsLog.vue';

// "Ferramentas": the AI agents' tools grouped by integration, each with its switch and
// fixed rules; the numbers those rules use; a test bench and the latest calls.
const { t } = useI18n();

const tools = ref([]);
const config = ref({});
const limits = ref({});
const googleMapsKeySaved = ref(false);
const isLoading = ref(false);
const isSaving = ref(false);
const logRef = ref(null);

const groups = computed(() => {
  const byIntegration = {};
  tools.value.forEach(tool => {
    byIntegration[tool.integration] = byIntegration[tool.integration] || [];
    byIntegration[tool.integration].push(tool);
  });
  return Object.entries(byIntegration).map(([integration, items]) => ({
    integration,
    items,
  }));
});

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
      config: newConfig || config.value,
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
          v-for="group in groups"
          :key="group.integration"
          class="flex flex-col gap-2"
        >
          <h3 class="m-0 text-heading-3 text-n-slate-12">
            {{ $t(`AGENT_TOOLS.INTEGRATION.${group.integration}`) }}
          </h3>
          <div
            v-for="tool in group.items"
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
          :config="config"
          :limits="limits"
          :is-saving="isSaving"
          :google-maps-key-saved="googleMapsKeySaved"
          @save="save"
        />

        <ToolTestBench :tools="tools" @ran="logRef?.load()" />

        <ToolRunsLog ref="logRef" />
      </div>
    </template>
  </SettingsLayout>
</template>
