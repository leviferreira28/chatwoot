import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useUISettings } from 'dashboard/composables/useUISettings';
import HubsoftAPI from 'dashboard/api/hubsoft';
import ZapsignAPI from 'dashboard/api/zapsign';
import KzSignaturesAPI from 'dashboard/api/kzSignatures';
import { HUBSOFT_SECTIONS } from 'dashboard/helper/hubsoft';

export const CONTACT_TAB = 'contact';
// The ERP's single icon on the rail; its areas (Cliente, Financeiro...) are tabs inside the panel
export const ERP_TAB = 'erp';
// The contracts sent for signature, when the account has the ZapSign key or the Assinatura
// KzChat with its certificate
export const CONTRACTS_TAB = 'contracts';

// Whether the account has HubSoft, asked once per page load and shared by the side
// rail and the side panel
export const isHubsoftEnabled = ref(false);
// The most days of a payment promise, set in the HubSoft settings
export const hubsoftMaxPromiseDays = ref(1);
// Whether agents may see the PPPoE password in the "Rede" tab
export const hubsoftShowPppoePassword = ref(false);
let hubsoftStatusRequest = null;

export const isZapsignEnabled = ref(false);
let zapsignStatusRequest = null;

export const isKzSignatureEnabled = ref(false);
let kzSignatureStatusRequest = null;

export const loadZapsignStatus = () => {
  zapsignStatusRequest ??= ZapsignAPI.status()
    .then(response => {
      isZapsignEnabled.value = Boolean(response.data.enabled);
    })
    .catch(() => {
      zapsignStatusRequest = null;
    });
  return zapsignStatusRequest;
};

// Off (404) when the account's plan doesn't include the KzSign
export const loadKzSignatureStatus = () => {
  kzSignatureStatusRequest ??= KzSignaturesAPI.status()
    .then(response => {
      isKzSignatureEnabled.value = Boolean(response.data.enabled);
    })
    .catch(() => {
      isKzSignatureEnabled.value = false;
    });
  return kzSignatureStatusRequest;
};

export const loadHubsoftStatus = () => {
  hubsoftStatusRequest ??= HubsoftAPI.status()
    .then(response => {
      isHubsoftEnabled.value = response.data.enabled;
      hubsoftMaxPromiseDays.value = response.data.max_promise_days || 1;
      hubsoftShowPppoePassword.value = Boolean(
        response.data.show_pppoe_password
      );
    })
    .catch(() => {
      hubsoftStatusRequest = null;
    });
  return hubsoftStatusRequest;
};

// Tabs of the conversation side panel, grouped by where the data comes from: the icon rail
// has the contact (KzChat), the ERP (HubSoft) and the contracts; the ERP's areas are tabs at
// the top of its panel, which remembers the last one opened.
export function useConversationSideTabs() {
  const { t } = useI18n();
  const { uiSettings, updateUISettings } = useUISettings();

  loadHubsoftStatus();
  loadZapsignStatus();
  loadKzSignatureStatus();

  const erpSections = computed(() =>
    isHubsoftEnabled.value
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
      : []
  );

  const contractTabs = computed(() =>
    isZapsignEnabled.value || isKzSignatureEnabled.value
      ? [
          {
            key: CONTRACTS_TAB,
            icon: 'i-lucide-file-signature',
            label: t('CONVERSATION_SIDE_TABS.CONTRACTS'),
          },
        ]
      : []
  );

  const contactTab = computed(() => ({
    key: CONTACT_TAB,
    icon: 'i-lucide-user-round',
    label: t('CONVERSATION_SIDE_TABS.CONTACT'),
  }));

  // Every tab the panel can show, the ERP's areas included
  const tabs = computed(() => [
    contactTab.value,
    ...erpSections.value,
    ...contractTabs.value,
  ]);

  // The icons of the rail: one for the ERP, whatever area of it is open
  const railTabs = computed(() => [
    contactTab.value,
    ...(erpSections.value.length
      ? [
          {
            key: ERP_TAB,
            icon: 'i-lucide-database',
            label: t('CONVERSATION_SIDE_TABS.ERP'),
          },
        ]
      : []),
    ...contractTabs.value,
  ]);

  const isErpSection = key =>
    erpSections.value.some(section => section.key === key);

  const isPanelOpen = computed(
    () => !!uiSettings.value.is_contact_sidebar_open
  );

  // A saved HubSoft tab falls back to the contact when HubSoft is not available
  const activeTab = computed(() => {
    const saved = uiSettings.value.conversation_side_tab;
    return tabs.value.some(tab => tab.key === saved) ? saved : CONTACT_TAB;
  });

  const activeRailTab = computed(() =>
    isErpSection(activeTab.value) ? ERP_TAB : activeTab.value
  );

  // Clicking the open tab closes the panel, any other tab opens it on that tab
  const selectTab = key => {
    const isSameOpenTab = isPanelOpen.value && activeTab.value === key;
    updateUISettings({
      is_contact_sidebar_open: !isSameOpenTab,
      conversation_side_tab: key,
      ...(isErpSection(key) ? { erp_last_section: key } : {}),
    });
  };

  // An area of the ERP, from the tabs inside its panel: never closes the panel
  const selectSection = key => {
    updateUISettings({
      is_contact_sidebar_open: true,
      conversation_side_tab: key,
      erp_last_section: key,
    });
  };

  // The rail's ERP icon opens the area used last (Cliente the first time)
  const selectRailTab = key => {
    if (key !== ERP_TAB) {
      selectTab(key);
      return;
    }
    if (isPanelOpen.value && activeRailTab.value === ERP_TAB) {
      updateUISettings({ is_contact_sidebar_open: false });
      return;
    }
    const last = uiSettings.value.erp_last_section;
    selectSection(isErpSection(last) ? last : HUBSOFT_SECTIONS.CUSTOMER);
  };

  return {
    tabs,
    railTabs,
    erpSections,
    activeTab,
    activeRailTab,
    isPanelOpen,
    isErpSection,
    selectTab,
    selectSection,
    selectRailTab,
  };
}
