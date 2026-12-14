<script setup>
import { computed } from 'vue';
import NextButton from 'dashboard/components-next/button/Button.vue';
import Avatar from 'next/avatar/Avatar.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import BaseTable from 'dashboard/components-next/table/BaseTable.vue';
import BaseTableRow from 'dashboard/components-next/table/BaseTableRow.vue';
import BaseTableCell from 'dashboard/components-next/table/BaseTableCell.vue';
import { useI18n } from 'vue-i18n';

const props = defineProps({
  agentList: {
    type: Array,
    default: () => [],
  },
  selectedAgents: {
    type: Array,
    default: () => [],
  },
  updateSelectedAgents: {
    type: Function,
    default: () => {},
  },
  isWorking: {
    type: Boolean,
    default: false,
  },
  submitButtonText: {
    type: String,
    default: '',
  },
  // { [agentId]: { receives_auto_assignment, distribution_weight, assignment_limit, supervisor } }; when
  // given, each selected agent shows whether they take part in the automatic distribution,
  // their weight for the "Por peso" mode and their own simultaneous limit (blank: the inbox's)
  distributionSettings: {
    type: Object,
    default: null,
  },
  updateDistributionSetting: {
    type: Function,
    default: () => {},
  },
});

const MIN_WEIGHT = 1;
const MAX_WEIGHT = 10;

const { t } = useI18n();

const selectedAgentCount = computed(() => props.selectedAgents.length);

const allAgentsSelected = computed(
  () =>
    props.selectedAgents.length === props.agentList.length &&
    props.agentList.length > 0
);

const someAgentsSelected = computed(
  () => props.selectedAgents.length > 0 && !allAgentsSelected.value
);

const disableSubmitButton = computed(() => selectedAgentCount.value === 0);

const isAgentSelected = agentId => {
  return props.selectedAgents.includes(agentId);
};

const handleSelectAgent = agentId => {
  const shouldRemove = isAgentSelected(agentId);

  let result = [];
  if (shouldRemove) {
    result = props.selectedAgents.filter(item => item !== agentId);
  } else {
    result = [...props.selectedAgents, agentId];
  }

  props.updateSelectedAgents(result);
};

const toggleSelectAll = () => {
  if (allAgentsSelected.value) {
    props.updateSelectedAgents([]);
  } else {
    const result = props.agentList.map(item => item.id);
    props.updateSelectedAgents(result);
  }
};

const showDistribution = computed(() => Boolean(props.distributionSettings));

const headers = computed(() => [
  '',
  t('TEAMS_SETTINGS.AGENTS.AGENT'),
  t('TEAMS_SETTINGS.AGENTS.EMAIL'),
  ...(showDistribution.value
    ? [
        t('TEAMS_SETTINGS.AGENTS.RECEIVES_AUTO_ASSIGNMENT'),
        t('TEAMS_SETTINGS.AGENTS.DISTRIBUTION_WEIGHT'),
        t('TEAMS_SETTINGS.AGENTS.ASSIGNMENT_LIMIT'),
        t('TEAMS_SETTINGS.AGENTS.SUPERVISOR'),
      ]
    : []),
]);

const settingFor = agentId =>
  props.distributionSettings?.[agentId] || {
    receives_auto_assignment: true,
    distribution_weight: MIN_WEIGHT,
  };

const setReceives = (agentId, value) => {
  props.updateDistributionSetting(agentId, {
    receives_auto_assignment: value,
  });
};

const setWeight = (agentId, event) => {
  const weight = Math.min(
    MAX_WEIGHT,
    Math.max(MIN_WEIGHT, Math.round(Number(event.target.value) || MIN_WEIGHT))
  );
  event.target.value = weight;
  props.updateDistributionSetting(agentId, { distribution_weight: weight });
};

// A supervisor follows the team on the live monitor
const setSupervisor = (agentId, value) => {
  props.updateDistributionSetting(agentId, { supervisor: value });
};

// Blank keeps the inbox's limit
const setLimit = (agentId, event) => {
  const value = Math.round(Number(event.target.value));
  const limit = value > 0 ? value : null;
  event.target.value = limit ?? '';
  props.updateDistributionSetting(agentId, { assignment_limit: limit });
};
</script>

<template>
  <BaseTable :headers="headers" :items="agentList">
    <template #header-0>
      <div class="flex items-center">
        <Checkbox
          :model-value="allAgentsSelected"
          :indeterminate="someAgentsSelected"
          :title="$t('TEAMS_SETTINGS.AGENTS.SELECT_ALL')"
          @change="toggleSelectAll"
        />
      </div>
    </template>

    <template #row="{ items }">
      <BaseTableRow v-for="agent in items" :key="agent.id" :item="agent">
        <template #default>
          <BaseTableCell class="w-5">
            <div class="flex items-center">
              <Checkbox
                :model-value="isAgentSelected(agent.id)"
                @change="() => handleSelectAgent(agent.id)"
              />
            </div>
          </BaseTableCell>

          <BaseTableCell class="min-w-0 max-w-40">
            <div class="flex items-center gap-2 min-w-0">
              <Avatar
                :src="agent.thumbnail"
                :name="agent.name"
                :status="agent.availability_status"
                :size="24"
                hide-offline-status
                rounded-full
                class="flex-shrink-0"
              />
              <h4 class="text-heading-3 mb-0 text-n-slate-12 truncate">
                {{ agent.name }}
              </h4>
            </div>
          </BaseTableCell>

          <BaseTableCell class="min-w-0">
            <span class="text-body-main text-n-slate-11 truncate block">
              {{ agent.email || '---' }}
            </span>
          </BaseTableCell>

          <template v-if="showDistribution">
            <BaseTableCell class="w-32">
              <Switch
                v-if="isAgentSelected(agent.id)"
                :model-value="settingFor(agent.id).receives_auto_assignment"
                @update:model-value="value => setReceives(agent.id, value)"
              />
            </BaseTableCell>
            <BaseTableCell class="w-24">
              <input
                v-if="isAgentSelected(agent.id)"
                type="number"
                class="!mb-0 !w-16 !h-8"
                :min="MIN_WEIGHT"
                :max="MAX_WEIGHT"
                :value="settingFor(agent.id).distribution_weight"
                :disabled="!settingFor(agent.id).receives_auto_assignment"
                @change="event => setWeight(agent.id, event)"
              />
            </BaseTableCell>
            <BaseTableCell class="w-24">
              <input
                v-if="isAgentSelected(agent.id)"
                type="number"
                class="!mb-0 !w-16 !h-8"
                min="1"
                :placeholder="
                  $t('TEAMS_SETTINGS.AGENTS.ASSIGNMENT_LIMIT_PLACEHOLDER')
                "
                :value="settingFor(agent.id).assignment_limit ?? ''"
                @change="event => setLimit(agent.id, event)"
              />
            </BaseTableCell>
            <BaseTableCell class="w-28">
              <Switch
                v-if="isAgentSelected(agent.id)"
                :model-value="!!settingFor(agent.id).supervisor"
                @update:model-value="value => setSupervisor(agent.id, value)"
              />
            </BaseTableCell>
          </template>
        </template>
      </BaseTableRow>
    </template>
  </BaseTable>

  <div
    class="sticky bottom-0 py-4 px-8 -mx-8 z-20 flex items-center justify-between bg-n-surface-1 border-t border-n-weak"
  >
    <p class="text-body-main text-n-slate-11 mb-0">
      {{
        $t('TEAMS_SETTINGS.AGENTS.SELECTED_COUNT', {
          selected: selectedAgents.length,
          total: agentList.length,
        })
      }}
    </p>
    <NextButton
      type="submit"
      :label="submitButtonText"
      :disabled="disableSubmitButton"
      :is-loading="isWorking"
    />
  </div>
</template>
