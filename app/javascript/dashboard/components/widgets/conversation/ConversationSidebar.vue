<script setup>
import { computed, onBeforeUnmount, watch } from 'vue';
import ContactPanel from 'dashboard/routes/dashboard/conversation/ContactPanel.vue';
import HubsoftPanel from 'dashboard/components-next/hubsoft/HubsoftPanel.vue';
import HubsoftLead from 'dashboard/components-next/hubsoft/HubsoftLead.vue';
import HubsoftSectionTabs from 'dashboard/components-next/hubsoft/HubsoftSectionTabs.vue';
import ZapsignPanel from 'dashboard/components-next/zapsign/ZapsignPanel.vue';
import { HUBSOFT_SECTIONS } from 'dashboard/helper/hubsoft';
import { queueState } from 'dashboard/helper/conversationQueue';
import {
  CONTACT_TAB,
  CONTRACTS_TAB,
  useConversationSideTabs,
} from 'dashboard/composables/useConversationSideTabs';
import { useUISettings } from 'dashboard/composables/useUISettings';
import { clearContractSigned } from 'dashboard/composables/useContractSigned';
import { useWindowSize } from '@vueuse/core';
import { vOnClickOutside } from '@vueuse/components';
import wootConstants from 'dashboard/constants/globals';

const props = defineProps({
  currentChat: {
    required: true,
    type: Object,
  },
});

const { uiSettings, updateUISettings } = useUISettings();
const {
  railTabs,
  activeTab: activeSideTab,
  activeRailTab,
  isErpSection,
  selectRailTab,
} = useConversationSideTabs();
const { width: windowWidth } = useWindowSize();

const activeTab = computed(() => {
  const { is_contact_sidebar_open: isContactSidebarOpen } = uiSettings.value;

  if (isContactSidebarOpen) {
    return 0;
  }
  return null;
});

// Until an agent takes or starts the conversation (Espera, Automação, Iniciar atendimento),
// and once it is resolved (until reopened), its contact and customer tabs are for reading:
// nothing in them can be changed or run
const isResolved = computed(() => props.currentChat.status === 'resolved');
const isReadOnly = computed(
  () => isResolved.value || Boolean(queueState(props.currentChat))
);

const isSmallScreen = computed(
  () => windowWidth.value < wootConstants.SMALL_SCREEN_BREAKPOINT
);

const closeContactPanel = () => {
  if (isSmallScreen.value && uiSettings.value?.is_contact_sidebar_open) {
    updateUISettings({
      is_contact_sidebar_open: false,
      is_copilot_panel_open: false,
    });
  }
};

// On a phone the icon rail is hidden, so the panel brings its own tabs and a close button
const openSideTab = key => {
  if (key !== activeRailTab.value) selectRailTab(key);
};

const closePanel = () => {
  updateUISettings({
    is_contact_sidebar_open: false,
    is_copilot_panel_open: false,
  });
};

// On small screens the panel covers the conversation, so it closes when the agent moves to
// another conversation or leaves it, as in ZPRO. Not on mount: the panel only mounts once
// the agent opened it, and closing it right away kept it from ever showing on a phone.
watch(() => props.currentChat?.id, closeContactPanel);

// Opening Contratos takes away the green dot of a newly signed contract
watch(
  () => [
    props.currentChat?.id,
    activeSideTab.value,
    uiSettings.value?.is_contact_sidebar_open,
  ],
  ([id, tab, isOpen]) => {
    if (isOpen && tab === CONTRACTS_TAB) clearContractSigned(id);
  },
  { immediate: true }
);
onBeforeUnmount(closeContactPanel);
</script>

<template>
  <div
    v-on-click-outside="[
      () => closeContactPanel(),
      {
        ignore: [
          'dialog.ProseMirror-prompt-backdrop',
          '[data-popover-content]',
          '[data-popover-backdrop]',
          '[data-sidepanel-switch]',
        ],
      },
    ]"
    class="bg-n-surface-2 h-full overflow-hidden flex flex-col fixed inset-0 z-40 w-full transition-transform duration-300 ease-in-out ltr:right-0 rtl:left-0 md:static md:w-[320px] md:min-w-[320px] ltr:border-l rtl:border-r border-n-weak 2xl:min-w-[360px] 2xl:w-[360px] shadow-lg md:shadow-none"
    :class="[
      {
        'md:flex': activeTab === 0,
        'md:hidden': activeTab !== 0,
      },
    ]"
  >
    <div
      class="flex md:hidden items-center gap-1 px-2 py-2 border-b border-n-weak"
    >
      <div class="flex flex-1 gap-1 overflow-x-auto">
        <button
          v-for="tab in railTabs"
          :key="tab.key"
          type="button"
          class="flex items-center gap-1 shrink-0 px-2.5 py-1.5 rounded-lg text-xs"
          :class="
            activeRailTab === tab.key
              ? 'bg-n-brand/10 text-n-brand'
              : 'text-n-slate-11 hover:bg-n-alpha-2'
          "
          @click="openSideTab(tab.key)"
        >
          <span class="size-4" :class="tab.icon" />
          {{ tab.label }}
        </button>
      </div>
      <button
        type="button"
        class="grid place-content-center shrink-0 size-8 rounded-lg text-n-slate-11 hover:bg-n-alpha-2"
        :aria-label="$t('DIALOG.BUTTONS.CLOSE')"
        @click="closePanel"
      >
        <span class="i-lucide-x size-4" />
      </button>
    </div>
    <p
      v-if="isReadOnly"
      class="flex items-center gap-2 mb-0 px-4 py-2 border-b border-n-weak text-label-small text-n-slate-11"
    >
      <span class="i-lucide-lock size-3.5 shrink-0" />
      {{
        isResolved
          ? $t('CONVERSATION_SIDE_TABS.READ_ONLY_RESOLVED')
          : $t('CONVERSATION_SIDE_TABS.READ_ONLY')
      }}
    </p>
    <HubsoftSectionTabs
      v-if="isErpSection(activeSideTab)"
      :conversation="currentChat"
    />
    <fieldset
      :disabled="isReadOnly"
      class="flex flex-1 min-w-0 m-0 p-0 border-0 overflow-auto"
    >
      <ContactPanel
        v-if="activeSideTab === CONTACT_TAB"
        :conversation-id="currentChat.id"
        :inbox-id="currentChat.inbox_id"
      />
      <HubsoftLead
        v-else-if="activeSideTab === HUBSOFT_SECTIONS.LEAD"
        class="w-full"
        :conversation-id="currentChat.id"
      />
      <ZapsignPanel
        v-else-if="activeSideTab === CONTRACTS_TAB"
        class="w-full"
        :conversation-id="currentChat.id"
      />
      <HubsoftPanel
        v-else
        class="w-full"
        :conversation-id="currentChat.id"
        :section="activeSideTab"
      />
    </fieldset>
  </div>
</template>
