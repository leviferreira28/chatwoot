<script>
import { defineAsyncComponent, ref, computed, watch } from 'vue';
import { useRoute } from 'vue-router';

import NextSidebar from 'next/sidebar/Sidebar.vue';
import WootKeyShortcutModal from 'dashboard/components/widgets/modal/WootKeyShortcutModal.vue';
import AddAccountModal from 'dashboard/components/app/AddAccountModal.vue';
import UpgradePage from 'dashboard/routes/dashboard/upgrade/UpgradePage.vue';

import { useUISettings } from 'dashboard/composables/useUISettings';
import { useAccount } from 'dashboard/composables/useAccount';
import { useAccountAppearance } from 'dashboard/composables/useAccountAppearance';
import { useUnreadTabBadge } from 'dashboard/composables/useUnreadTabBadge';
import CustomerCallDialog from 'dashboard/components-next/softphone/CustomerCallDialog.vue';
import ReturnToQueueDialog from 'dashboard/components-next/conversationQueue/ReturnToQueueDialog.vue';
import { useRingingCallsOnLoad } from 'dashboard/composables/useRingingCallsOnLoad';
import { useWindowSize } from '@vueuse/core';

import wootConstants from 'dashboard/constants/globals';
import { isUpgradePageBypassRoute } from 'dashboard/helper/routeHelpers';

const CommandBar = defineAsyncComponent(
  () => import('./commands/commandbar.vue')
);
const CommandBarV2 = defineAsyncComponent(
  () => import('dashboard/modules/command-bar/CommandBar.vue')
);

const FloatingCallWidget = defineAsyncComponent(
  () => import('dashboard/components-next/call/FloatingCallWidget.vue')
);

import CopilotLauncher from 'dashboard/components-next/copilot/CopilotLauncher.vue';
import CopilotContainer from 'dashboard/components/copilot/CopilotContainer.vue';
import AgentPauseOverlay from 'dashboard/components-next/agentPause/AgentPauseOverlay.vue';
import Softphone from 'dashboard/components-next/softphone/Softphone.vue';
import InternalChatWindow from 'dashboard/components-next/internalChat/InternalChatWindow.vue';
import AgentTopBar from 'dashboard/components-next/topbar/AgentTopBar.vue';
import AppointmentAlerts from 'dashboard/components-next/appointments/AppointmentAlerts.vue';
import ColleagueInvitationAlerts from 'dashboard/components-next/colleagueInvitations/ColleagueInvitationAlerts.vue';
import GuidedTour from 'dashboard/components-next/tour/GuidedTour.vue';
import NovidadesNotice from 'dashboard/components-next/novidades/NovidadesNotice.vue';
import TemplateStatusToast from 'dashboard/components-next/templates/TemplateStatusToast.vue';
import WhatsappQrLostBanner from 'dashboard/components-next/whatsappQr/WhatsappQrLostBanner.vue';
import SupportAccessBanner from 'dashboard/components-next/supportAccess/SupportAccessBanner.vue';
import TrialBanner from 'dashboard/components-next/kzPlans/TrialBanner.vue';
import { useRecentPages } from 'dashboard/composables/useRecentPages';

import MobileSidebarLauncher from 'dashboard/components-next/sidebar/MobileSidebarLauncher.vue';
import QuickReadDialog from 'dashboard/components/widgets/conversation/QuickReadDialog.vue';
import { useCallsStore } from 'dashboard/stores/calls';

export default {
  components: {
    QuickReadDialog,
    NovidadesNotice,
    TemplateStatusToast,
    WhatsappQrLostBanner,
    SupportAccessBanner,
    TrialBanner,
    NextSidebar,
    CommandBar,
    CommandBarV2,
    WootKeyShortcutModal,
    AddAccountModal,
    UpgradePage,
    CopilotLauncher,
    CopilotContainer,
    AgentPauseOverlay,
    Softphone,
    InternalChatWindow,
    AgentTopBar,
    AppointmentAlerts,
    ColleagueInvitationAlerts,
    GuidedTour,
    FloatingCallWidget,
    MobileSidebarLauncher,
    CustomerCallDialog,
    ReturnToQueueDialog,
  },
  setup() {
    const upgradePageRef = ref(null);
    const { uiSettings, updateUISettings } = useUISettings();
    const { accountId } = useAccount();
    const { width: windowWidth } = useWindowSize();
    const callsStore = useCallsStore();
    useRingingCallsOnLoad();
    const { load: loadAppearance } = useAccountAppearance();
    useUnreadTabBadge();
    const route = useRoute();
    const { trackRoute } = useRecentPages();
    watch(
      () => route.fullPath,
      () => trackRoute(route),
      { immediate: true }
    );
    watch(
      accountId,
      id => {
        if (id) loadAppearance().catch(() => {});
      },
      { immediate: true }
    );

    return {
      uiSettings,
      updateUISettings,
      accountId,
      upgradePageRef,
      windowWidth,
      hasActiveCall: computed(() => callsStore.hasActiveCall),
      hasIncomingCall: computed(() => callsStore.hasIncomingCall),
    };
  },
  data() {
    return {
      showAccountModal: false,
      showCreateAccountModal: false,
      showShortcutModal: false,
      isMobileSidebarOpen: false,
    };
  },
  computed: {
    isSmallScreen() {
      return this.windowWidth < wootConstants.SMALL_SCREEN_BREAKPOINT;
    },
    showUpgradePage() {
      return this.upgradePageRef?.shouldShowUpgradePage;
    },
    isAccountPaywalled() {
      return this.upgradePageRef?.isAccountPaywalled;
    },
    hasCommandBarV2() {
      return this.uiSettings.command_bar_v2 === true;
    },
    bypassUpgradePage() {
      return isUpgradePageBypassRoute(this.$route.name);
    },
    previouslyUsedDisplayType() {
      const {
        previously_used_conversation_display_type: conversationDisplayType,
      } = this.uiSettings;
      return conversationDisplayType;
    },
  },
  watch: {
    isSmallScreen: {
      handler() {
        const { LAYOUT_TYPES } = wootConstants;
        if (window.innerWidth <= wootConstants.SMALL_SCREEN_BREAKPOINT) {
          this.updateUISettings({
            conversation_display_type: LAYOUT_TYPES.EXPANDED,
          });
        } else {
          this.updateUISettings({
            conversation_display_type: this.previouslyUsedDisplayType,
          });
        }
      },
      immediate: true,
    },
  },
  methods: {
    toggleMobileSidebar() {
      this.isMobileSidebarOpen = !this.isMobileSidebarOpen;
    },
    closeMobileSidebar() {
      this.isMobileSidebarOpen = false;
    },
    openCreateAccountModal() {
      this.showAccountModal = false;
      this.showCreateAccountModal = true;
    },
    closeCreateAccountModal() {
      this.showCreateAccountModal = false;
    },
    toggleAccountModal() {
      this.showAccountModal = !this.showAccountModal;
    },
    toggleKeyShortcutModal() {
      this.showShortcutModal = true;
    },
    closeKeyShortcutModal() {
      this.showShortcutModal = false;
    },
  },
};
</script>

<template>
  <div class="flex flex-grow overflow-hidden text-n-slate-12">
    <NextSidebar
      :is-mobile-sidebar-open="isMobileSidebarOpen"
      @toggle-account-modal="toggleAccountModal"
      @open-key-shortcut-modal="toggleKeyShortcutModal"
      @close-key-shortcut-modal="closeKeyShortcutModal"
      @show-create-account-modal="openCreateAccountModal"
      @close-mobile-sidebar="closeMobileSidebar"
    />

    <div class="flex flex-col flex-1 h-full w-full min-w-0 min-h-0">
      <AgentTopBar
        v-if="!showUpgradePage"
        @toggle-sidebar="toggleMobileSidebar"
      />
      <SupportAccessBanner />
      <TrialBanner />
      <WhatsappQrLostBanner v-if="!showUpgradePage" />
      <AppointmentAlerts v-if="!showUpgradePage" />
      <ColleagueInvitationAlerts v-if="!showUpgradePage" />
      <main
        class="relative flex flex-1 w-full min-h-0 px-0 overflow-hidden bg-n-surface-1"
      >
        <UpgradePage
          v-show="showUpgradePage"
          ref="upgradePageRef"
          :bypass-upgrade-page="bypassUpgradePage"
        >
          <MobileSidebarLauncher
            :is-mobile-sidebar-open="isMobileSidebarOpen"
            @toggle="toggleMobileSidebar"
          />
        </UpgradePage>
        <template v-if="!showUpgradePage">
          <router-view />
          <CopilotLauncher />
          <CopilotContainer />
          <AgentPauseOverlay />
          <GuidedTour />
          <NovidadesNotice />
          <TemplateStatusToast />
          <Softphone />
          <CustomerCallDialog />
          <ReturnToQueueDialog />
          <InternalChatWindow />
          <FloatingCallWidget v-if="hasActiveCall || hasIncomingCall" />
        </template>
        <CommandBarV2
          v-if="hasCommandBarV2"
          :is-paywalled="isAccountPaywalled"
        />
        <CommandBar v-else :is-paywalled="isAccountPaywalled" />
        <AddAccountModal
          :show="showCreateAccountModal"
          @close-account-create-modal="closeCreateAccountModal"
        />
        <QuickReadDialog />
        <WootKeyShortcutModal
          v-model:show="showShortcutModal"
          @close="closeKeyShortcutModal"
          @clickaway="closeKeyShortcutModal"
        />
      </main>
    </div>
  </div>
</template>
