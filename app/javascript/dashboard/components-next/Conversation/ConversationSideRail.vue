<script setup>
import {
  CONTRACTS_TAB,
  useConversationSideTabs,
} from 'dashboard/composables/useConversationSideTabs';
import { hasContractSigned } from 'dashboard/composables/useContractSigned';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import { useMapGetter } from 'dashboard/composables/store';
import { useHubsoftAlert } from 'dashboard/composables/useHubsoftAlert';
import { HUBSOFT_SECTIONS } from 'dashboard/helper/hubsoft';
import {
  assistantProfile,
  isAssistantColumnOpen,
  isAssistantEnabled,
  loadAssistantStatus,
} from 'dashboard/composables/useAssistant';

// Icon rail between the messages and the side panel, one icon per panel tab
const { tabs, activeTab, isPanelOpen, selectTab } = useConversationSideTabs();

// A red dot on Suporte while the customer has an alert in HubSoft
const currentChat = useMapGetter('getSelectedChat');
const alerts = useHubsoftAlert().alertsFor(currentChat);
// The assistant (mascot) opens its own column, beside whichever tab is open
loadAssistantStatus();
const toggleAssistant = () => {
  isAssistantColumnOpen.value = !isAssistantColumnOpen.value;
};

const hasAlert = key =>
  key === HUBSOFT_SECTIONS.SUPPORT && alerts.value.length > 0;

// A green dot on Contratos when the customer signed and nobody opened the tab since
const hasSignedContract = key =>
  key === CONTRACTS_TAB && hasContractSigned(currentChat.value?.id);
</script>

<template>
  <nav
    data-tour="side-rail"
    class="hidden md:flex flex-col items-center gap-1 w-14 flex-shrink-0 py-2 bg-n-surface-1 ltr:border-l rtl:border-r border-n-weak"
  >
    <button
      v-for="tab in tabs"
      :key="tab.key"
      type="button"
      class="flex flex-col items-center gap-0.5 w-12 py-1.5 rounded-lg text-xxs leading-tight"
      :class="
        isPanelOpen && activeTab === tab.key
          ? 'bg-n-brand/10 text-n-brand'
          : 'text-n-slate-11 hover:bg-n-alpha-2 hover:text-n-slate-12'
      "
      :aria-pressed="isPanelOpen && activeTab === tab.key"
      @click="selectTab(tab.key)"
    >
      <span class="relative">
        <span class="block size-5" :class="tab.icon" />
        <span
          v-if="hasAlert(tab.key)"
          class="absolute -top-0.5 -end-1 size-2.5 rounded-full bg-n-ruby-9 ring-2 ring-n-surface-1"
        />
        <span
          v-else-if="hasSignedContract(tab.key)"
          class="absolute -top-0.5 -end-1 size-2.5 rounded-full bg-n-teal-9 ring-2 ring-n-surface-1"
        />
      </span>
      {{ tab.label }}
    </button>
    <button
      v-if="isAssistantEnabled"
      type="button"
      class="flex flex-col items-center gap-0.5 w-12 py-1.5 mt-1 rounded-lg text-xxs leading-tight"
      :class="
        isAssistantColumnOpen
          ? 'bg-n-iris-3 text-n-iris-11'
          : 'text-n-slate-11 hover:bg-n-alpha-2 hover:text-n-slate-12'
      "
      :aria-pressed="isAssistantColumnOpen"
      @click="toggleAssistant"
    >
      <span class="block size-5 i-lucide-sparkles" />
      <span class="truncate max-w-full">
        {{ assistantProfile.name || $t('ASSISTANT.TITLE') }}
      </span>
    </button>
    <HelpTip
      class="mt-auto"
      :title="$t('HELP_TIP.SIDE_RAIL.TITLE')"
      :text="$t('HELP_TIP.SIDE_RAIL.TEXT')"
    />
  </nav>
</template>
