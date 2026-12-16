import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useUISettings } from 'dashboard/composables/useUISettings';
import HubsoftAPI from 'dashboard/api/hubsoft';
import { HUBSOFT_SECTIONS } from 'dashboard/helper/hubsoft';
import {
  isAssistantEnabled,
  loadAssistantStatus,
} from 'dashboard/composables/useAssistant';

export const CONTACT_TAB = 'contact';
export const ASSISTANT_TAB = 'assistant';

// Whether the account has HubSoft, asked once per page load and shared by the side
// rail and the side panel
export const isHubsoftEnabled = ref(false);
let hubsoftStatusRequest = null;

const loadHubsoftStatus = () => {
  hubsoftStatusRequest ??= HubsoftAPI.status()
    .then(response => {
      isHubsoftEnabled.value = response.data.enabled;
    })
    .catch(() => {
      hubsoftStatusRequest = null;
    });
  return hubsoftStatusRequest;
};

// Tabs of the conversation side panel, picked from the icon rail next to it:
// the Chatwoot contact panel and, when the account has HubSoft, one tab per area.
export function useConversationSideTabs() {
  const { t } = useI18n();
  const { uiSettings, updateUISettings } = useUISettings();

  loadHubsoftStatus();
  loadAssistantStatus();

  const tabs = computed(() => [
    {
      key: CONTACT_TAB,
      icon: 'i-lucide-user-round',
      label: t('CONVERSATION_SIDE_TABS.CONTACT'),
    },
    ...(isHubsoftEnabled.value
      ? [
          {
            key: HUBSOFT_SECTIONS.CUSTOMER,
            icon: 'i-lucide-id-card',
            label: t('CONVERSATION_SIDE_TABS.CUSTOMER'),
          },
          {
            key: HUBSOFT_SECTIONS.FINANCE,
            icon: 'i-lucide-receipt-text',
            label: t('CONVERSATION_SIDE_TABS.FINANCE'),
          },
          {
            key: HUBSOFT_SECTIONS.SUPPORT,
            icon: 'i-lucide-headset',
            label: t('CONVERSATION_SIDE_TABS.SUPPORT'),
          },
          {
            key: HUBSOFT_SECTIONS.NETWORK,
            icon: 'i-lucide-wifi',
            label: t('CONVERSATION_SIDE_TABS.NETWORK'),
          },
          {
            key: HUBSOFT_SECTIONS.LEAD,
            icon: 'i-lucide-radar',
            label: t('CONVERSATION_SIDE_TABS.LEAD'),
          },
        ]
      : []),
    ...(isAssistantEnabled.value
      ? [
          {
            key: ASSISTANT_TAB,
            icon: 'i-lucide-sparkles',
            label: t('CONVERSATION_SIDE_TABS.ASSISTANT'),
          },
        ]
      : []),
  ]);

  const isPanelOpen = computed(
    () => !!uiSettings.value.is_contact_sidebar_open
  );

  // A saved HubSoft tab falls back to the contact when HubSoft is not available
  const activeTab = computed(() => {
    const saved = uiSettings.value.conversation_side_tab;
    return tabs.value.some(tab => tab.key === saved) ? saved : CONTACT_TAB;
  });

  // Clicking the open tab closes the panel, any other tab opens it on that tab
  const selectTab = key => {
    const isSameOpenTab = isPanelOpen.value && activeTab.value === key;
    updateUISettings({
      is_contact_sidebar_open: !isSameOpenTab,
      conversation_side_tab: key,
    });
  };

  return { tabs, activeTab, isPanelOpen, selectTab };
}
