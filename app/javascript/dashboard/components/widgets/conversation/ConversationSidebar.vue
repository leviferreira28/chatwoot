<script setup>
import { computed, onBeforeUnmount, watch } from 'vue';
import ContactPanel from 'dashboard/routes/dashboard/conversation/ContactPanel.vue';
import HubsoftPanel from 'dashboard/components-next/hubsoft/HubsoftPanel.vue';
import HubsoftLead from 'dashboard/components-next/hubsoft/HubsoftLead.vue';
import AssistantChat from 'dashboard/components-next/assistant/AssistantChat.vue';
import { HUBSOFT_SECTIONS } from 'dashboard/helper/hubsoft';
import {
  ASSISTANT_TAB,
  CONTACT_TAB,
  useConversationSideTabs,
} from 'dashboard/composables/useConversationSideTabs';
import { useUISettings } from 'dashboard/composables/useUISettings';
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
  tabs: sideTabs,
  activeTab: activeSideTab,
  selectTab,
} = useConversationSideTabs();
const { width: windowWidth } = useWindowSize();

const activeTab = computed(() => {
  const { is_contact_sidebar_open: isContactSidebarOpen } = uiSettings.value;

  if (isContactSidebarOpen) {
    return 0;
  }
  return null;
});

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
  if (key !== activeSideTab.value) selectTab(key);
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
          v-for="tab in sideTabs"
          :key="tab.key"
          type="button"
          class="flex items-center gap-1 shrink-0 px-2.5 py-1.5 rounded-lg text-xs"
          :class="
            activeSideTab === tab.key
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
    <div class="flex flex-1 overflow-auto">
      <ContactPanel
        v-if="activeSideTab === CONTACT_TAB"
        :conversation-id="currentChat.id"
        :inbox-id="currentChat.inbox_id"
      />
      <AssistantChat
        v-else-if="activeSideTab === ASSISTANT_TAB"
        :key="currentChat.id"
        :conversation-id="currentChat.id"
      />
      <HubsoftLead
        v-else-if="activeSideTab === HUBSOFT_SECTIONS.LEAD"
        class="w-full"
        :conversation-id="currentChat.id"
      />
      <HubsoftPanel
        v-else
        class="w-full"
        :conversation-id="currentChat.id"
        :section="activeSideTab"
      />
    </div>
  </div>
</template>
