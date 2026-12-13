<script setup>
import { computed, onBeforeUnmount, watch } from 'vue';
import ContactPanel from 'dashboard/routes/dashboard/conversation/ContactPanel.vue';
import HubsoftPanel from 'dashboard/components-next/hubsoft/HubsoftPanel.vue';
import HubsoftLead from 'dashboard/components-next/hubsoft/HubsoftLead.vue';
import { HUBSOFT_SECTIONS } from 'dashboard/helper/hubsoft';
import {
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
const { activeTab: activeSideTab } = useConversationSideTabs();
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
    class="bg-n-surface-2 h-full overflow-hidden flex flex-col fixed top-0 z-40 w-full max-w-sm transition-transform duration-300 ease-in-out ltr:right-0 rtl:left-0 md:static md:w-[320px] md:min-w-[320px] ltr:border-l rtl:border-r border-n-weak 2xl:min-w-[360px] 2xl:w-[360px] shadow-lg md:shadow-none"
    :class="[
      {
        'md:flex': activeTab === 0,
        'md:hidden': activeTab !== 0,
      },
    ]"
  >
    <div class="flex flex-1 overflow-auto">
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
      <HubsoftPanel
        v-else
        class="w-full"
        :conversation-id="currentChat.id"
        :section="activeSideTab"
      />
    </div>
  </div>
</template>
