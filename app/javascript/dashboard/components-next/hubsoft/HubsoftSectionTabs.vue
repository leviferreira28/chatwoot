<script setup>
import { computed } from 'vue';
import { useConversationSideTabs } from 'dashboard/composables/useConversationSideTabs';
import { useHubsoftAlert } from 'dashboard/composables/useHubsoftAlert';
import { HUBSOFT_SECTIONS } from 'dashboard/helper/hubsoft';

// The ERP's areas at the top of its panel (Cliente, Financeiro, Suporte, Rede, Lead), with the
// ERP's name and whether the conversation's registration is identified
const props = defineProps({
  conversation: { type: Object, required: true },
});

const { erpSections, activeTab, selectSection } = useConversationSideTabs();
const conversationRef = computed(() => props.conversation);
const hubsoftAlert = useHubsoftAlert();
const alerts = hubsoftAlert.alertsFor(conversationRef);
const suspended = hubsoftAlert.suspendedFor(conversationRef);
const identified = hubsoftAlert.identifiedFor(conversationRef);

// Red on the area that explains it: alerts in Suporte, a suspended service in Financeiro
const hasAlert = key =>
  (key === HUBSOFT_SECTIONS.SUPPORT && alerts.value.length > 0) ||
  (key === HUBSOFT_SECTIONS.FINANCE && Boolean(suspended.value));
</script>

<template>
  <div class="flex flex-col gap-2 px-3 pt-3">
    <div class="flex items-center justify-between gap-2">
      <h3 class="text-heading-3 text-n-slate-12">
        {{ $t('CONVERSATION_SIDE_TABS.ERP') }}
      </h3>
      <span
        v-if="identified"
        class="px-2 py-0.5 rounded-full text-label-small bg-n-teal-3 text-n-teal-11"
      >
        {{ $t('CONVERSATION_SIDE_TABS.IDENTIFIED') }}
      </span>
    </div>
    <div
      role="tablist"
      class="flex gap-0.5 p-0.5 rounded-lg bg-n-alpha-1 overflow-x-auto"
    >
      <button
        v-for="section in erpSections"
        :key="section.key"
        type="button"
        role="tab"
        :aria-selected="activeTab === section.key"
        class="relative flex-1 shrink-0 px-2 py-1.5 rounded-md text-label-small whitespace-nowrap"
        :class="
          activeTab === section.key
            ? 'bg-n-brand/10 text-n-brand font-medium'
            : 'text-n-slate-11 hover:bg-n-alpha-2 hover:text-n-slate-12'
        "
        @click="selectSection(section.key)"
      >
        {{ section.label }}
        <span
          v-if="hasAlert(section.key)"
          class="absolute top-1 end-1 size-1.5 rounded-full bg-n-ruby-9"
        />
      </button>
    </div>
  </div>
</template>
