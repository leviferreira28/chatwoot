<script setup>
import { useConversationSideTabs } from 'dashboard/composables/useConversationSideTabs';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';

// Icon rail between the messages and the side panel, one icon per panel tab
const { tabs, activeTab, isPanelOpen, selectTab } = useConversationSideTabs();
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
      <span class="size-5" :class="tab.icon" />
      {{ tab.label }}
    </button>
    <HelpTip
      class="mt-auto"
      :title="$t('HELP_TIP.SIDE_RAIL.TITLE')"
      :text="$t('HELP_TIP.SIDE_RAIL.TEXT')"
    />
  </nav>
</template>
