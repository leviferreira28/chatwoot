<script setup>
import { useConversationFolders } from 'dashboard/composables/useConversationFolders';
import { h, ref, computed, onMounted, watch } from 'vue';
import { provideSidebarContext, useSidebarResize } from './provider';
import { useAccount } from 'dashboard/composables/useAccount';
import { useConfig } from 'dashboard/composables/useConfig';
import { useKbd } from 'dashboard/composables/utils/useKbd';
import { useUISettings } from 'dashboard/composables/useUISettings';
import { useCommandBar } from '@chatwoot/jumpbar';
import { useMapGetter } from 'dashboard/composables/store';
import { useStore } from 'vuex';
import { useI18n } from 'vue-i18n';
import { useSidebarKeyboardShortcuts } from './useSidebarKeyboardShortcuts';
import { vOnClickOutside } from '@vueuse/components';
import { FEATURE_FLAGS } from 'dashboard/featureFlags';
import { useWindowSize, useEventListener } from '@vueuse/core';

import Button from 'dashboard/components-next/button/Button.vue';
import SidebarSection from './SidebarSection.vue';
import SidebarRail from './SidebarRail.vue';
import { useRoute, useRouter } from 'vue-router';
import { buildSidebarSections, containsRoute } from './sidebarSections';
import SidebarPhoneShortcut from './SidebarPhoneShortcut.vue';
import { useSoftphone } from 'dashboard/composables/useSoftphone';
import SidebarProfileMenu from './SidebarProfileMenu.vue';
import SidebarChangelogCard from './SidebarChangelogCard.vue';
import SidebarQuickToggles from './SidebarQuickToggles.vue';
import ChannelLeaf from './ChannelLeaf.vue';
import ChannelIcon from 'next/icon/ChannelIcon.vue';
import EmojiIcon from 'next/emoji-icon-picker/EmojiIcon.vue';
import SidebarAccountSwitcher from './SidebarAccountSwitcher.vue';
import { useAccountAppearance } from 'dashboard/composables/useAccountAppearance';
import { useAdmin } from 'dashboard/composables/useAdmin';
import Logo from 'next/icon/Logo.vue';
import ComposeConversation from 'dashboard/components-next/NewConversation/ComposeConversation.vue';
import FunctionSearchDialog from './FunctionSearchDialog.vue';
import { flattenMenuItems } from 'dashboard/helper/functionSearch';
import {
  SIDEBAR_SORT_SECTIONS,
  getSidebarSortOptions,
  resolveSidebarSort,
  sortSidebarItems,
} from 'dashboard/helper/sidebarSort';

const props = defineProps({
  isMobileSidebarOpen: {
    type: Boolean,
    default: false,
  },
});

const emit = defineEmits([
  'closeKeyShortcutModal',
  'openKeyShortcutModal',
  'showCreateAccountModal',
  'closeMobileSidebar',
]);

const { accountScopedRoute, isOnChatwootCloud } = useAccount();
const { isEnterprise } = useConfig();
const store = useStore();

// Calls run on the enterprise-only API (cloud runs enterprise); hide the entry
// on community so it doesn't lead to a dashboard/CTA the backend can't serve.
const isCallsAvailable = computed(
  () => isOnChatwootCloud.value || isEnterprise
);
const searchShortcut = useKbd([`$mod`, 'k']);
const commandBar = useCommandBar();
const functionSearchRef = ref(null);
const openFunctionSearch = () => functionSearchRef.value?.open();
const { t } = useI18n();
const { isConfigured: hasSoftphone } = useSoftphone();

const isACustomBrandedInstance = useMapGetter(
  'globalConfig/isACustomBrandedInstance'
);
const isRTL = useMapGetter('accounts/isRTL');

const { width: windowWidth } = useWindowSize();
const isMobile = computed(() => windowWidth.value < 768);

const accountId = useMapGetter('getCurrentAccountId');
const currentUserId = useMapGetter('getCurrentUserID');
const isFeatureEnabledonAccount = useMapGetter(
  'accounts/isFeatureEnabledonAccount'
);

const isMonitorsAvailable = computed(
  () =>
    (isOnChatwootCloud.value || isEnterprise) &&
    [FEATURE_FLAGS.REPORTS, FEATURE_FLAGS.CONVERSATION_MONITORS].every(flag =>
      isFeatureEnabledonAccount.value(accountId.value, flag)
    )
);

const { uiSettings } = useUISettings();
const hasCommandBarV2 = computed(
  () => uiSettings.value.command_bar_v2 === true
);

const hasAdvancedAssignment = computed(() => {
  return isFeatureEnabledonAccount.value(
    accountId.value,
    FEATURE_FLAGS.ADVANCED_ASSIGNMENT
  );
});

const hasConversationUnreadCounts = computed(() => {
  return isFeatureEnabledonAccount.value(
    accountId.value,
    FEATURE_FLAGS.CONVERSATION_UNREAD_COUNTS
  );
});

const hasFilteredUnreadCounts = computed(() => {
  return (
    hasConversationUnreadCounts.value &&
    isFeatureEnabledonAccount.value(
      accountId.value,
      FEATURE_FLAGS.UNREAD_COUNT_FOR_FILTERS
    )
  );
});

const hasCaptainMcpServers = computed(() => {
  return isFeatureEnabledonAccount.value(
    accountId.value,
    FEATURE_FLAGS.CAPTAIN_MCP_SERVERS
  );
});

const fetchConversationUnreadCounts = ([currentAccountId, isEnabled]) => {
  if (!currentAccountId) return;

  if (!isEnabled) {
    store.dispatch('conversationUnreadCounts/clear');
    return;
  }

  store.dispatch('conversationUnreadCounts/get');
};

const fetchSidebarSortPreferences = ([currentAccountId, userId]) => {
  if (!currentAccountId || !userId) return;
  store.dispatch('sidebarSortPreferences/initialize');
};

const toggleShortcutModalFn = show => {
  if (show) {
    emit('openKeyShortcutModal');
  } else {
    emit('closeKeyShortcutModal');
  }
};

useSidebarKeyboardShortcuts(toggleShortcutModalFn);

const expandedItem = ref(null);

const setExpandedItem = name => {
  expandedItem.value = expandedItem.value === name ? null : name;
};

const {
  sidebarWidth,
  setSidebarWidth,
  saveWidth,
  snapToExpanded,
  COLLAPSED_THRESHOLD,
} = useSidebarResize();

// The menu's panel beside the rail, and the area shown over the screen while it is closed
const isPanelOpen = ref(true);
const peekSection = ref(null);
const closePanel = () => {
  isPanelOpen.value = false;
  peekSection.value = null;
};

// Widths saved while the menu was an icon-only rail open the panel at the usual width
const panelWidth = computed(() =>
  sidebarWidth.value < COLLAPSED_THRESHOLD ? 232 : sidebarWidth.value
);

// On mobile, sidebar is always expanded (flyout mode)
const { sidebarStyle: appearanceSidebarStyle } = useAccountAppearance();
const { isAdmin } = useAdmin();
const currentUser = useMapGetter('getCurrentUser');
// Agents whose permission group has "Monitorar setor" open the live monitor for their teams
const isTeamSupervisor = computed(
  () =>
    !!currentUser.value?.accounts?.find(
      account => account.id === accountId.value
    )?.team_supervisor
);

const isSuperAdmin = computed(() => currentUser.value?.type === 'SuperAdmin');

// The rail replaced the icon-only mode: when shown, the panel is always the full list
const isEffectivelyCollapsed = computed(() => false);

// Resize handle logic
const isResizing = ref(false);
const startX = ref(0);
const startWidth = ref(0);

provideSidebarContext({
  expandedItem,
  setExpandedItem,
  isCollapsed: isEffectivelyCollapsed,
  sidebarWidth,
  isResizing,
});

// Get clientX from mouse or touch event
const getClientX = event =>
  event.touches ? event.touches[0].clientX : event.clientX;

const onResizeStart = event => {
  isResizing.value = true;
  startX.value = getClientX(event);
  startWidth.value = panelWidth.value;
  Object.assign(document.body.style, {
    cursor: 'col-resize',
    userSelect: 'none',
  });
  // Prevent default to avoid scrolling on touch
  event.preventDefault();
};

const onResizeMove = event => {
  if (!isResizing.value) return;

  const delta = isRTL.value
    ? startX.value - getClientX(event)
    : getClientX(event) - startX.value;
  setSidebarWidth(startWidth.value + delta);
};

const onResizeEnd = () => {
  if (!isResizing.value) return;

  isResizing.value = false;
  Object.assign(document.body.style, { cursor: '', userSelect: '' });

  // Dragged narrow, the panel closes (the rail stays) and opens again at the usual width
  if (sidebarWidth.value < COLLAPSED_THRESHOLD) {
    snapToExpanded();
    closePanel();
  } else {
    saveWidth();
  }
};

const onResizeHandleDoubleClick = () => closePanel();

// Support both mouse and touch events
useEventListener(document, 'mousemove', onResizeMove);
useEventListener(document, 'mouseup', onResizeEnd);
useEventListener(document, 'touchmove', onResizeMove, { passive: false });
useEventListener(document, 'touchend', onResizeEnd);

const inboxes = useMapGetter('inboxes/getUsableInboxes');
const labels = useMapGetter('labels/getLabelsOnSidebar');
const allUnreadCount = useMapGetter(
  'conversationUnreadCounts/getAllUnreadCount'
);
const getInboxUnreadCount = useMapGetter(
  'conversationUnreadCounts/getInboxUnreadCount'
);
const getLabelUnreadCount = useMapGetter(
  'conversationUnreadCounts/getLabelUnreadCount'
);
const getTeamUnreadCount = useMapGetter(
  'conversationUnreadCounts/getTeamUnreadCount'
);
const mentionsUnreadCount = useMapGetter(
  'conversationUnreadCounts/getMentionsUnreadCount'
);
const getFolderUnreadCount = useMapGetter(
  'conversationUnreadCounts/getFolderUnreadCount'
);
const teams = useMapGetter('teams/getMyTeams');
const contactCustomViews = useMapGetter('customViews/getContactCustomViews');
const conversationCustomViews = useMapGetter(
  'customViews/getConversationCustomViews'
);
const getSidebarSectionSort = useMapGetter(
  'sidebarSortPreferences/getSectionSort'
);

onMounted(() => {
  store.dispatch('labels/get');
  store.dispatch('inboxes/get');
  store.dispatch('notifications/unReadCount');
  store.dispatch('teams/get');
  store.dispatch('attributes/get');
  store.dispatch('customViews/get', 'conversation');
  store.dispatch('customViews/get', 'contact');
});

watch([accountId, hasConversationUnreadCounts], fetchConversationUnreadCounts, {
  immediate: true,
});

watch([accountId, currentUserId], fetchSidebarSortPreferences, {
  immediate: true,
});

const hasUnreadCountsForSection = section => {
  if (section === SIDEBAR_SORT_SECTIONS.FOLDERS) {
    return hasFilteredUnreadCounts.value;
  }

  return hasConversationUnreadCounts.value;
};

const getSortOptionsForSection = section =>
  getSidebarSortOptions(section, {
    hasUnreadCounts: hasUnreadCountsForSection(section),
  });

const getSortForSection = section =>
  resolveSidebarSort(section, getSidebarSectionSort.value(section), {
    hasUnreadCounts: hasUnreadCountsForSection(section),
  });

const updateSortPreference = (section, sortBy) => {
  store.dispatch('sidebarSortPreferences/setSectionSort', {
    section,
    sortBy,
  });
};

const buildSortConfig = section => ({
  sortOptions: getSortOptionsForSection(section),
  activeSort: getSortForSection(section),
  onSortChange: sortBy => updateSortPreference(section, sortBy),
});

// "Minhas pastas": the agent's folders and those shared with them
const { folders: kzFolders, loadOnce: loadKzFolders } =
  useConversationFolders();
loadKzFolders().catch(() => {});

const sortedFolders = computed(() =>
  sortSidebarItems(conversationCustomViews.value, {
    sortBy: getSortForSection(SIDEBAR_SORT_SECTIONS.FOLDERS),
    labelKey: view => view.name,
    unreadCountKey: view => getFolderUnreadCount.value(view.id),
  })
);

const sortedTeams = computed(() =>
  sortSidebarItems(teams.value, {
    sortBy: getSortForSection(SIDEBAR_SORT_SECTIONS.TEAMS),
    labelKey: team => team.name,
    unreadCountKey: team => getTeamUnreadCount.value(team.id),
  })
);

const sortedInboxes = computed(() =>
  sortSidebarItems(inboxes.value, {
    sortBy: getSortForSection(SIDEBAR_SORT_SECTIONS.CHANNELS),
    labelKey: inbox => inbox.name,
    unreadCountKey: inbox => getInboxUnreadCount.value(inbox.id),
  })
);

const sortedLabels = computed(() =>
  sortSidebarItems(labels.value, {
    sortBy: getSortForSection(SIDEBAR_SORT_SECTIONS.LABELS),
    labelKey: label => label.title,
    unreadCountKey: label => getLabelUnreadCount.value(label.id),
  })
);

const closeMobileSidebar = () => {
  if (!props.isMobileSidebarOpen) return;
  emit('closeMobileSidebar');
};

const newReportRoutes = () => [
  {
    name: 'Reports Agent',
    label: t('SIDEBAR.REPORTS_AGENT'),
    to: accountScopedRoute('agent_reports_index'),
    activeOn: ['agent_reports_show'],
  },
  {
    name: 'Reports Label',
    label: t('SIDEBAR.REPORTS_LABEL'),
    to: accountScopedRoute('label_reports_index'),
  },
  {
    name: 'Reports Inbox',
    label: t('SIDEBAR.REPORTS_INBOX'),
    to: accountScopedRoute('inbox_reports_index'),
    activeOn: ['inbox_reports_show'],
  },
  {
    name: 'Reports Team',
    label: t('SIDEBAR.REPORTS_TEAM'),
    to: accountScopedRoute('team_reports_index'),
    activeOn: ['team_reports_show'],
  },
];

const reportRoutes = computed(() => newReportRoutes());

const menuItems = computed(() => {
  // Order of use: daily work (conversations, contacts, team chat), then management
  // (panel, supervision, reports, campaigns), then setup, and what's new last
  return [
    {
      name: 'Home',
      label: t('HOME.SIDEBAR'),
      icon: 'i-lucide-house',
      to: accountScopedRoute('kz_home'),
      activeOn: ['kz_home'],
    },
    {
      // Atendimentos opens the list at once; below it only what is used: Menções (while one
      // is unread), Pastas (saved filters and "Minhas pastas" together), Encerrados, and
      // the filters by team, channel and label
      name: 'Conversation',
      label: t('SIDEBAR.CONVERSATIONS'),
      icon: 'i-lucide-message-circle',
      to: accountScopedRoute('home'),
      activeOn: ['home', 'inbox_conversation'],
      children: [
        ...(!hasFilteredUnreadCounts.value || mentionsUnreadCount.value > 0
          ? [
              {
                name: 'Mentions',
                label: t('SIDEBAR.MENTIONED_CONVERSATIONS'),
                icon: 'i-lucide-at-sign',
                badgeCount: hasFilteredUnreadCounts.value
                  ? mentionsUnreadCount.value
                  : 0,
                activeOn: ['conversation_through_mentions'],
                to: accountScopedRoute('conversation_mentions'),
              },
            ]
          : []),
        {
          name: 'Folders',
          label: t('SIDEBAR.CUSTOM_VIEWS_FOLDER'),
          icon: 'i-lucide-folder',
          activeOn: [
            'conversations_through_folders',
            'conversation_through_kz_folder',
          ],
          ...buildSortConfig(SIDEBAR_SORT_SECTIONS.FOLDERS),
          collapsible: true,
          showTreeLine: true,
          children: [
            // Saved filters: their conversations come in by themselves
            ...sortedFolders.value.map(view => ({
              name: `${view.name}-${view.id}`,
              label: view.name,
              icon: 'i-lucide-filter',
              badgeCount: hasFilteredUnreadCounts.value
                ? getFolderUnreadCount.value(view.id)
                : 0,
              to: accountScopedRoute('folder_conversations', { id: view.id }),
            })),
            // "Minhas pastas": the agent puts conversations in them
            ...kzFolders.value.map(folder => ({
              name: `kz-folder-${folder.id}`,
              label: `${folder.name} (${folder.conversation_ids.length})`,
              icon: 'i-lucide-folder-heart',
              to: accountScopedRoute('kz_folder_conversations', {
                folderId: folder.id,
              }),
            })),
            {
              name: 'Kz Folders Manage',
              label: t('KZ_FOLDERS.MANAGE'),
              icon: 'i-lucide-settings-2',
              to: accountScopedRoute('kz_folders_manage'),
            },
          ],
        },
        {
          name: 'Closed',
          label: t('SIDEBAR.CLOSED_CONVERSATIONS'),
          icon: 'i-lucide-archive',
          activeOn: ['conversation_through_closed'],
          to: accountScopedRoute('conversation_closed'),
        },
        {
          name: 'Teams',
          label: t('SIDEBAR.TEAMS'),
          icon: 'i-lucide-users',
          activeOn: ['conversations_through_team'],
          ...buildSortConfig(SIDEBAR_SORT_SECTIONS.TEAMS),
          collapsible: true,
          showTreeLine: true,
          children: sortedTeams.value.map(team => ({
            name: `${team.name}-${team.id}`,
            label: team.name,
            badgeCount: getTeamUnreadCount.value(team.id),
            icon: team.icon
              ? h(EmojiIcon, {
                  value: team.icon,
                  color: team.icon_color,
                  class: 'size-3.5',
                })
              : undefined,
            to: accountScopedRoute('team_conversations', { teamId: team.id }),
          })),
        },
        {
          name: 'Channels',
          label: t('SIDEBAR.CHANNELS'),
          icon: 'i-lucide-mailbox',
          activeOn: ['conversation_through_inbox'],
          ...buildSortConfig(SIDEBAR_SORT_SECTIONS.CHANNELS),
          collapsible: true,
          showTreeLine: true,
          children: sortedInboxes.value.map(inbox => ({
            name: `${inbox.name}-${inbox.id}`,
            label: inbox.name,
            badgeCount: getInboxUnreadCount.value(inbox.id),
            icon: h(ChannelIcon, { inbox, class: 'size-[16px]' }),
            to: accountScopedRoute('inbox_dashboard', { inbox_id: inbox.id }),
            component: leafProps =>
              h(ChannelLeaf, {
                label: leafProps.label,
                active: leafProps.active,
                inbox,
                badgeCount: leafProps.badgeCount,
              }),
          })),
        },
        {
          name: 'Labels',
          label: t('SIDEBAR.LABELS'),
          icon: 'i-lucide-tag',
          activeOn: ['conversations_through_label'],
          ...buildSortConfig(SIDEBAR_SORT_SECTIONS.LABELS),
          collapsible: true,
          showTreeLine: true,
          children: sortedLabels.value.map(label => ({
            name: `${label.title}-${label.id}`,
            label: label.title,
            badgeCount: getLabelUnreadCount.value(label.id),
            icon: h('span', {
              class: `size-[8px] rounded-sm`,
              style: { backgroundColor: label.color },
            }),
            to: accountScopedRoute('label_conversations', {
              label: label.title,
            }),
          })),
        },
      ],
    },
    {
      name: 'Inbox',
      label: t('SIDEBAR.INBOX'),
      icon: 'i-lucide-inbox',
      to: accountScopedRoute('inbox_view'),
      activeOn: ['inbox_view', 'inbox_view_conversation'],
      getterKeys: {
        count: 'notifications/getUnreadCount',
      },
    },
    {
      name: 'Appointments',
      label: t('APPOINTMENTS.TITLE'),
      icon: 'i-lucide-calendar-clock',
      to: accountScopedRoute('appointments_index'),
      activeOn: ['appointments_index'],
    },
    {
      name: 'Contacts',
      label: t('SIDEBAR.CONTACTS'),
      icon: 'i-lucide-contact',
      children: [
        {
          name: 'All Contacts',
          label: t('SIDEBAR.ALL_CONTACTS'),
          to: accountScopedRoute(
            'contacts_dashboard_index',
            {},
            { page: 1, search: undefined }
          ),
          activeOn: ['contacts_dashboard_index', 'contacts_edit'],
        },
        {
          name: 'Active',
          label: t('SIDEBAR.ACTIVE'),
          to: accountScopedRoute('contacts_dashboard_active'),
          activeOn: ['contacts_dashboard_active'],
        },
        ...(isAdmin.value
          ? [
              {
                name: 'Contact Duplicates',
                label: t('CONTACT_DUPLICATES.TITLE'),
                icon: 'i-lucide-copy',
                to: accountScopedRoute('contacts_duplicates'),
                activeOn: ['contacts_duplicates'],
              },
            ]
          : []),
        {
          name: 'Segments',
          icon: 'i-lucide-group',
          label: t('SIDEBAR.CUSTOM_VIEWS_SEGMENTS'),
          collapsible: true,
          showTreeLine: true,
          children: contactCustomViews.value.map(view => ({
            name: `${view.name}-${view.id}`,
            label: view.name,
            to: accountScopedRoute(
              'contacts_dashboard_segments_index',
              { segmentId: view.id },
              { page: 1 }
            ),
            activeOn: [
              'contacts_dashboard_segments_index',
              'contacts_edit_segment',
            ],
          })),
        },
        {
          name: 'Tagged With',
          icon: 'i-lucide-tag',
          label: t('SIDEBAR.TAGGED_WITH'),
          collapsible: true,
          showTreeLine: true,
          children: labels.value.map(label => ({
            name: `${label.title}-${label.id}`,
            label: label.title,
            icon: h('span', {
              class: `size-[8px] rounded-sm`,
              style: { backgroundColor: label.color },
            }),
            to: accountScopedRoute(
              'contacts_dashboard_labels_index',
              { label: label.title },
              { page: 1, search: undefined }
            ),
            activeOn: [
              'contacts_dashboard_labels_index',
              'contacts_edit_label',
            ],
          })),
        },
      ],
    },
    {
      name: 'Companies',
      label: t('SIDEBAR.COMPANIES'),
      icon: 'i-lucide-building-2',
      children: [
        {
          name: 'All Companies',
          label: t('SIDEBAR.ALL_COMPANIES'),
          to: accountScopedRoute(
            'companies_dashboard_index',
            {},
            { page: 1, search: undefined }
          ),
          activeOn: ['companies_dashboard_index', 'companies_dashboard_show'],
        },
      ],
    },
    {
      name: 'Internal Chat',
      label: t('INTERNAL_CHAT.SIDEBAR'),
      icon: 'i-lucide-messages-square',
      to: accountScopedRoute('internal_chat_index'),
      activeOn: ['internal_chat_index'],
    },
    ...(isCallsAvailable.value
      ? [
          {
            name: 'Calls',
            label: t('SIDEBAR.CALLS'),
            icon: 'i-lucide-phone',
            to: accountScopedRoute('calls_dashboard_index'),
            activeOn: ['calls_dashboard_index'],
          },
        ]
      : []),
    {
      name: 'Painel',
      label: t('PAINEL.SIDEBAR'),
      icon: 'i-lucide-chart-column',
      to: accountScopedRoute('kz_painel'),
      activeOn: ['kz_painel'],
    },
    ...(isAdmin.value || isTeamSupervisor.value
      ? [
          {
            name: 'Supervision',
            label: t('SUPERVISION.SIDEBAR'),
            icon: 'i-lucide-monitor-dot',
            to: accountScopedRoute('supervision_index'),
            activeOn: ['supervision_index'],
          },
        ]
      : []),
    {
      name: 'Reports',
      label: t('SIDEBAR.REPORTS'),
      icon: 'i-lucide-chart-spline',
      children: [
        {
          name: 'Report Overview',
          label: t('SIDEBAR.REPORTS_OVERVIEW'),
          to: accountScopedRoute('account_overview_reports'),
        },
        {
          name: 'Report Conversation',
          label: t('SIDEBAR.REPORTS_CONVERSATION'),
          to: accountScopedRoute('conversation_reports'),
        },
        ...reportRoutes.value,
        {
          name: 'Reports CSAT',
          label: t('SIDEBAR.CSAT'),
          to: accountScopedRoute('csat_reports'),
        },
        {
          name: 'Reports SLA',
          label: t('SIDEBAR.REPORTS_SLA'),
          to: accountScopedRoute('sla_reports'),
        },
        {
          name: 'Reports Bot',
          label: t('SIDEBAR.REPORTS_BOT'),
          to: accountScopedRoute('bot_reports'),
        },
        {
          name: 'Reports Pauses',
          label: t('AGENT_PAUSE.REPORT.SIDEBAR'),
          to: accountScopedRoute('pause_reports'),
        },
        {
          name: 'Reports Returns',
          label: t('CONVERSATION_QUEUE.REPORT.SIDEBAR'),
          to: accountScopedRoute('return_reports'),
        },
        {
          name: 'Reports Calls',
          label: t('SOFTPHONE.REPORT.SIDEBAR'),
          to: accountScopedRoute('call_reports'),
        },
        {
          name: 'Reports Meta',
          label: t('META_REPORT.SIDEBAR'),
          to: accountScopedRoute('meta_reports'),
        },
        {
          name: 'Reports Audit',
          label: t('QUALITY_AUDIT.SIDEBAR'),
          to: accountScopedRoute('quality_audit_reports'),
        },
        ...(isMonitorsAvailable.value
          ? [
              {
                name: 'Monitors',
                label: t('MONITORS.TITLE'),
                to: accountScopedRoute('monitor_reports_index'),
                activeOn: ['monitor_reports_show'],
              },
            ]
          : []),
      ],
    },
    {
      name: 'Campaigns',
      label: t('SIDEBAR.CAMPAIGNS'),
      icon: 'i-lucide-megaphone',
      children: [
        {
          name: 'Live chat',
          label: t('SIDEBAR.LIVE_CHAT'),
          to: accountScopedRoute('campaigns_livechat_index'),
        },
        {
          name: 'SMS',
          label: t('SIDEBAR.SMS'),
          to: accountScopedRoute('campaigns_sms_index'),
        },
        {
          name: 'WhatsApp',
          label: t('SIDEBAR.WHATSAPP'),
          to: accountScopedRoute('campaigns_whatsapp_index'),
        },
      ],
    },
    {
      name: 'Captain',
      icon: 'i-woot-captain',
      label: t('SIDEBAR.CAPTAIN'),
      activeOn: ['captain_assistants_create_index'],
      children: [
        {
          name: 'Overview',
          label: t('SIDEBAR.CAPTAIN_OVERVIEW'),
          activeOn: ['captain_assistants_overview_index'],
          to: accountScopedRoute('captain_assistants_index', {
            navigationPath: 'captain_assistants_overview_index',
          }),
        },
        {
          name: 'FAQs',
          label: t('SIDEBAR.CAPTAIN_RESPONSES'),
          activeOn: [
            'captain_assistants_responses_index',
            'captain_assistants_faq_suggestions',
          ],
          to: accountScopedRoute('captain_assistants_index', {
            navigationPath: 'captain_assistants_responses_index',
          }),
        },
        {
          name: 'Documents',
          label: t('SIDEBAR.CAPTAIN_DOCUMENTS'),
          activeOn: ['captain_assistants_documents_index'],
          to: accountScopedRoute('captain_assistants_index', {
            navigationPath: 'captain_assistants_documents_index',
          }),
        },
        {
          name: 'Scenarios',
          label: t('SIDEBAR.CAPTAIN_SCENARIOS'),
          activeOn: ['captain_assistants_scenarios_index'],
          to: accountScopedRoute('captain_assistants_index', {
            navigationPath: 'captain_assistants_scenarios_index',
          }),
        },
        {
          name: 'Playground',
          label: t('SIDEBAR.CAPTAIN_PLAYGROUND'),
          activeOn: ['captain_assistants_playground_index'],
          to: accountScopedRoute('captain_assistants_index', {
            navigationPath: 'captain_assistants_playground_index',
          }),
        },
        {
          name: 'Inboxes',
          label: t('SIDEBAR.CAPTAIN_INBOXES'),
          activeOn: ['captain_assistants_inboxes_index'],
          to: accountScopedRoute('captain_assistants_index', {
            navigationPath: 'captain_assistants_inboxes_index',
          }),
        },
        {
          name: 'Tools',
          label: hasCaptainMcpServers.value
            ? t('SIDEBAR.CAPTAIN_TOOLS_AND_MCP')
            : t('SIDEBAR.CAPTAIN_TOOLS'),
          activeOn: [
            'captain_tools_index',
            'captain_tools_installed',
            'captain_tools_custom',
            'captain_tools_explore',
            'captain_mcp_servers_index',
          ],
          to: accountScopedRoute('captain_assistants_index', {
            navigationPath: 'captain_tools_index',
          }),
        },
        {
          name: 'Settings',
          label: t('SIDEBAR.CAPTAIN_SETTINGS'),
          activeOn: [
            'captain_assistants_settings_index',
            'captain_assistants_settings_system_index',
            'captain_assistants_settings_audience_index',
            'captain_assistants_settings_schedule_index',
            'captain_assistants_guidelines_index',
            'captain_assistants_guardrails_index',
          ],
          to: accountScopedRoute('captain_assistants_index', {
            navigationPath: 'captain_assistants_settings_index',
          }),
        },
      ],
    },
    {
      name: 'Portals',
      label: t('SIDEBAR.HELP_CENTER.TITLE'),
      icon: 'i-lucide-library-big',
      children: [
        {
          name: 'Articles',
          label: t('SIDEBAR.HELP_CENTER.ARTICLES'),
          activeOn: [
            'portals_articles_index',
            'portals_articles_new',
            'portals_articles_edit',
          ],
          to: accountScopedRoute('portals_index', {
            navigationPath: 'portals_articles_index',
          }),
        },
        {
          name: 'Categories',
          label: t('SIDEBAR.HELP_CENTER.CATEGORIES'),
          activeOn: [
            'portals_categories_index',
            'portals_categories_articles_index',
            'portals_categories_articles_edit',
          ],
          to: accountScopedRoute('portals_index', {
            navigationPath: 'portals_categories_index',
          }),
        },
        {
          name: 'Locales',
          label: t('SIDEBAR.HELP_CENTER.LOCALES'),
          activeOn: ['portals_locales_index'],
          to: accountScopedRoute('portals_index', {
            navigationPath: 'portals_locales_index',
          }),
        },
        {
          name: 'Settings',
          label: t('SIDEBAR.HELP_CENTER.SETTINGS'),
          activeOn: ['portals_settings_index'],
          to: accountScopedRoute('portals_index', {
            navigationPath: 'portals_settings_index',
          }),
        },
      ],
    },
    // Settings pages are entries of their own, placed in the sidebar groups
    ...[
      {
        name: 'Settings Account Settings',
        label: t('SIDEBAR.ACCOUNT_SETTINGS'),
        icon: 'i-lucide-briefcase',
        to: accountScopedRoute('general_settings_index'),
      },
      // {
      //   name: 'Settings Captain',
      //   label: t('SIDEBAR.CAPTAIN_AI'),
      //   icon: 'i-woot-captain',
      //   to: accountScopedRoute('captain_settings_index'),
      // },
      {
        name: 'Settings Agents',
        label: t('SIDEBAR.AGENTS'),
        icon: 'i-lucide-square-user',
        to: accountScopedRoute('agent_list'),
      },
      {
        name: 'Settings Teams',
        label: t('SIDEBAR.TEAMS'),
        icon: 'i-lucide-users',
        activeOn: [
          'settings_teams_list',
          'settings_teams_new',
          'settings_teams_finish',
          'settings_teams_add_agents',
          'settings_teams_show',
          'settings_teams_edit',
          'settings_teams_edit_members',
          'settings_teams_edit_finish',
        ],
        to: accountScopedRoute('settings_teams_list'),
      },
      ...(hasAdvancedAssignment.value
        ? [
            {
              name: 'Settings Agent Assignment',
              label: t('SIDEBAR.AGENT_ASSIGNMENT'),
              icon: 'i-lucide-user-cog',
              activeOn: [
                'assignment_policy_index',
                'agent_assignment_policy_index',
                'agent_assignment_policy_create',
                'agent_assignment_policy_edit',
                'agent_capacity_policy_index',
                'agent_capacity_policy_create',
                'agent_capacity_policy_edit',
              ],
              to: accountScopedRoute('assignment_policy_index'),
            },
          ]
        : []),
      {
        name: 'Settings Channel Sessions',
        label: t('SIDEBAR.CHANNEL_SESSIONS'),
        icon: 'i-lucide-radio-tower',
        activeOn: [
          'channel_sessions_index',
          'settings_inbox_list',
          'settings_inbox_show',
          'settings_inbox_new',
          'settings_inbox_finish',
          'settings_inboxes_page_channel',
          'settings_inboxes_add_agents',
        ],
        to: accountScopedRoute('channel_sessions_index'),
      },
      {
        name: 'Settings Standard Messages',
        label: t('SIDEBAR.STANDARD_MESSAGES'),
        icon: 'i-lucide-message-square-quote',
        to: accountScopedRoute('standard_messages_index'),
      },
      {
        name: 'Settings Templates',
        label: t('SIDEBAR.WHATSAPP_TEMPLATES'),
        icon: 'i-lucide-layout-template',
        to: accountScopedRoute('settings_templates'),
      },
      {
        name: 'Settings Labels',
        label: t('SIDEBAR.LABELS'),
        icon: 'i-lucide-tags',
        to: accountScopedRoute('labels_list'),
      },
      {
        name: 'Settings Custom Attributes',
        label: t('SIDEBAR.CUSTOM_ATTRIBUTES'),
        icon: 'i-lucide-code',
        to: accountScopedRoute('attributes_list'),
      },
      {
        name: 'Settings Automation',
        label: t('SIDEBAR.AUTOMATION'),
        icon: 'i-lucide-repeat',
        to: accountScopedRoute('automation_list'),
      },
      {
        name: 'Settings Agent Bots',
        label: t('SIDEBAR.AGENT_BOTS'),
        icon: 'i-lucide-bot',
        to: accountScopedRoute('agent_bots'),
      },
      {
        name: 'Settings Copilot',
        label: t('SIDEBAR.COPILOT'),
        icon: 'i-woot-captain',
        to: accountScopedRoute('copilot_settings_index'),
      },
      {
        name: 'Settings Macros',
        label: t('SIDEBAR.MACROS'),
        icon: 'i-lucide-toy-brick',
        to: accountScopedRoute('macros_wrapper'),
      },
      {
        name: 'Settings Canned Responses',
        label: t('SIDEBAR.CANNED_RESPONSES'),
        icon: 'i-lucide-message-square-quote',
        to: accountScopedRoute('canned_list'),
      },
      // Aparência is set by KzNet support only (a Super Admin in the account)
      ...(isSuperAdmin.value
        ? [
            {
              name: 'Settings Appearance',
              label: t('APPEARANCE.SIDEBAR'),
              icon: 'i-lucide-palette',
              to: accountScopedRoute('settings_appearance'),
            },
          ]
        : []),
      {
        name: 'Settings Pause Reasons',
        label: t('AGENT_PAUSE.REASONS.SIDEBAR'),
        icon: 'i-lucide-coffee',
        to: accountScopedRoute('pause_reasons_list'),
      },
      {
        name: 'Settings Integrations',
        label: t('INTEGRATION_HUB.SIDEBAR'),
        icon: 'i-lucide-blocks',
        to: accountScopedRoute('settings_integration_hub'),
      },
      {
        name: 'Settings Data',
        label: t('SIDEBAR.DATA'),
        icon: 'i-lucide-database',
        to: accountScopedRoute('settings_data_imports'),
      },
      {
        name: 'Settings Audit Logs',
        label: t('KZ_AUDIT.TITLE'),
        icon: 'i-lucide-file-search',
        to: accountScopedRoute('kz_audit_index'),
      },
      {
        name: 'Settings Permission Groups',
        label: t('PERMISSION_GROUPS.SIDEBAR'),
        icon: 'i-lucide-shield-check',
        to: accountScopedRoute('permission_groups_index'),
      },
      {
        name: 'Settings Credentials',
        label: t('CREDENTIALS.SIDEBAR'),
        icon: 'i-lucide-key-round',
        to: accountScopedRoute('credentials_index'),
      },
      {
        name: 'Settings AI Features',
        label: t('AI_FEATURES.SIDEBAR'),
        icon: 'i-lucide-sparkles',
        to: accountScopedRoute('ai_features_index'),
      },
      {
        name: 'Settings Agent Tools',
        label: t('AGENT_TOOLS.SIDEBAR'),
        icon: 'i-lucide-wrench',
        to: accountScopedRoute('agent_tools_index'),
      },
      {
        name: 'Settings AI Agents',
        label: t('AI_AGENTS.SIDEBAR'),
        icon: 'i-lucide-bot',
        to: accountScopedRoute('ai_agents_index'),
      },
      {
        name: 'Settings Service Reasons',
        label: t('SERVICE_REASONS.SIDEBAR'),
        icon: 'i-lucide-list-checks',
        to: accountScopedRoute('service_reasons_index'),
      },
      {
        name: 'Settings Knowledge Base',
        label: t('KNOWLEDGE_BASE.SIDEBAR'),
        icon: 'i-lucide-book-open',
        to: accountScopedRoute('knowledge_base_index'),
      },
      {
        name: 'Settings MCP Servers',
        label: t('MCP_SERVERS.SIDEBAR'),
        icon: 'i-lucide-plug',
        to: accountScopedRoute('mcp_servers_index'),
      },
      {
        name: 'Settings Custom Roles',
        label: t('SIDEBAR.CUSTOM_ROLES'),
        icon: 'i-lucide-shield-plus',
        to: accountScopedRoute('custom_roles_list'),
      },
      {
        name: 'Settings Sla',
        label: t('SIDEBAR.SLA'),
        icon: 'i-lucide-clock-alert',
        to: accountScopedRoute('sla_list'),
      },
      {
        name: 'Conversation Workflow',
        label: t('SIDEBAR.CONVERSATION_WORKFLOW'),
        icon: 'i-lucide-workflow',
        to: accountScopedRoute('conversation_workflow_index'),
      },
      {
        name: 'Settings Security',
        label: t('SIDEBAR.SECURITY'),
        icon: 'i-lucide-shield',
        to: accountScopedRoute('security_settings_index'),
      },
      {
        name: 'Settings Billing',
        label: t('SIDEBAR.BILLING'),
        icon: 'i-lucide-credit-card',
        to: accountScopedRoute('billing_settings_index'),
      },
    ],
    {
      name: 'Novidades',
      label: t('NOVIDADES.SIDEBAR'),
      icon: 'i-lucide-sparkles',
      to: accountScopedRoute('kz_novidades'),
      activeOn: ['kz_novidades'],
    },
  ];
});

const sidebarSections = computed(() => buildSidebarSections(menuItems.value));

// One group open at a time: opening another closes the previous one. It starts on the
// group of the current page, and going to a page of another group opens that one.
const route = useRoute();
const router = useRouter();
const resolveRoutePath = to => (to ? router.resolve(to)?.path || '/' : '/');
const activeSectionKey = computed(
  () =>
    sidebarSections.value.find(section =>
      section.groups.some(group =>
        group.items.some(item => containsRoute(item, route, resolveRoutePath))
      )
    )?.key
);
const openSection = ref(null);

watch(
  activeSectionKey,
  key => {
    if (key) openSection.value = key;
  },
  { immediate: true }
);

const toggleSection = key => {
  openSection.value = openSection.value === key ? null : key;
};

// The rail and its panel (computer only). The panel closes by itself when a conversation
// opens, unless the agent turned that off; resting on a rail button shows the area over
// the screen while the panel is closed.
const isAutoCollapse = computed(
  () => uiSettings.value.sidebar_auto_collapse !== false
);
const shownSection = computed(() => {
  const key = peekSection.value || openSection.value || activeSectionKey.value;
  return (
    sidebarSections.value.find(section => section.key === key) ||
    sidebarSections.value[0]
  );
});
const isPeeking = computed(
  () => !isMobile.value && !isPanelOpen.value && Boolean(peekSection.value)
);
const isPanelShown = computed(
  () => isMobile.value || isPanelOpen.value || isPeeking.value
);

const selectRailSection = key => {
  peekSection.value = null;
  if (isPanelOpen.value && shownSection.value?.key === key) {
    isPanelOpen.value = false;
    return;
  }
  openSection.value = key;
  isPanelOpen.value = true;
};
const peekRailSection = key => {
  if (!isPanelOpen.value) peekSection.value = key;
};
const endPeek = () => {
  peekSection.value = null;
};

watch(
  () => route.params.conversation_id || route.params.conversationId,
  conversationId => {
    if (conversationId && isAutoCollapse.value && !isMobile.value) {
      closePanel();
    }
  }
);

// A green dot on Atendimento while a conversation has an unread message
const unreadRailKeys = computed(() =>
  allUnreadCount.value > 0 ? ['SERVICE'] : []
);

// The function search shows each page under its group ("Administração › Atendentes")
const functionEntries = computed(() =>
  flattenMenuItems(
    sidebarSections.value.map(section => ({
      label: t(`SIDEBAR_SECTIONS.${section.key}`),
      children: section.groups.flatMap(group => group.items),
    }))
  )
);
</script>

<template>
  <aside
    v-on-click-outside="[
      closeMobileSidebar,
      {
        ignore: [
          '#mobile-sidebar-launcher',
          '[data-popover-content]',
          '[data-popover-backdrop]',
        ],
      },
    ]"
    class="bg-n-sidebar flex flex-col md:flex-row text-sm pb-px md:pb-0 fixed top-0 ltr:left-0 rtl:right-0 h-full z-40 w-[200px] md:w-auto md:relative md:flex-shrink-0 md:ltr:translate-x-0 md:rtl:translate-x-0 ltr:border-r rtl:border-l border-n-weak"
    :class="[
      {
        'shadow-lg md:shadow-none': isMobileSidebarOpen,
        'ltr:-translate-x-full rtl:translate-x-full': !isMobileSidebarOpen,
        'transition-transform duration-200 ease-out': !isResizing,
      },
    ]"
    :style="appearanceSidebarStyle"
    @mouseleave="endPeek"
  >
    <SidebarRail
      :sections="sidebarSections"
      :active-key="shownSection?.key"
      :is-panel-open="isPanelOpen"
      :unread-keys="unreadRailKeys"
      :home-route="accountScopedRoute('kz_home')"
      @select="selectRailSection"
      @peek="peekRailSection"
    >
      <template #bottom>
        <SidebarPhoneShortcut v-if="hasSoftphone" collapsed />
        <SidebarProfileMenu
          is-collapsed
          @open-key-shortcut-modal="emit('openKeyShortcutModal')"
        />
      </template>
    </SidebarRail>
    <div
      v-show="isPanelShown"
      class="relative flex flex-col flex-grow min-w-0 h-full bg-n-sidebar"
      :class="{
        'md:absolute md:top-0 ltr:md:left-[5rem] rtl:md:right-[5rem] md:z-50 md:shadow-lg ltr:md:border-r rtl:md:border-l md:border-n-weak':
          isPeeking,
      }"
      :style="isMobile ? undefined : { width: `${panelWidth}px` }"
    >
      <section class="grid mt-1 mb-4 gap-2">
        <div class="flex gap-2 items-center min-w-0 px-2">
          <router-link
            v-tooltip.bottom="$t('SIDEBAR.GO_HOME')"
            :to="accountScopedRoute('kz_home')"
            class="grid md:hidden flex-shrink-0 place-content-center size-6 rounded-md hover:bg-n-alpha-2"
            :aria-label="$t('SIDEBAR.GO_HOME')"
          >
            <Logo class="size-4" />
          </router-link>
          <SidebarAccountSwitcher
            class="flex-grow -mx-1 min-w-0"
            @show-create-account-modal="emit('showCreateAccountModal')"
          />
          <button
            v-tooltip.bottom="$t('SIDEBAR_TOGGLE.COLLAPSE')"
            type="button"
            class="hidden md:grid flex-shrink-0 place-content-center size-7 rounded-md text-n-slate-11 hover:text-n-slate-12 hover:bg-n-alpha-2"
            :aria-label="$t('SIDEBAR_TOGGLE.COLLAPSE')"
            @click="closePanel"
          >
            <span class="i-lucide-panel-left-close size-4" />
          </button>
        </div>
        <div class="flex gap-2 min-w-0 px-2">
          <div
            v-if="hasCommandBarV2"
            class="flex items-center w-full min-w-0 h-7 rounded-lg outline outline-1 outline-n-weak bg-n-button-color transition-all duration-100 ease-out"
          >
            <button
              type="button"
              class="flex flex-grow gap-2 items-center px-2 py-1 min-w-0 h-7"
              @click="openFunctionSearch"
            >
              <span
                class="flex-shrink-0 i-lucide-search size-4 text-n-slate-10"
              />
              <span
                class="flex-grow min-w-0 truncate text-start text-n-slate-10"
              >
                {{ t('FUNCTION_SEARCH.BUTTON') }}
              </span>
            </button>
            <button
              type="button"
              class="flex-shrink-0 px-2 h-full text-xs tracking-wide whitespace-nowrap rounded-e-lg text-n-slate-10 hover:text-n-slate-12 hover:bg-n-alpha-2 dark:hover:bg-n-slate-9/30"
              :title="t('COMMAND_BAR.SEARCH_PLACEHOLDER')"
              @click="commandBar.open()"
            >
              {{ searchShortcut }}
            </button>
          </div>
          <button
            v-else
            type="button"
            class="flex gap-2 items-center px-2 py-1 w-full min-w-0 h-7 rounded-lg outline outline-1 outline-n-weak bg-n-button-color transition-all duration-100 ease-out"
            @click="openFunctionSearch"
          >
            <span
              class="flex-shrink-0 i-lucide-search size-4 text-n-slate-10"
            />
            <span class="flex-grow min-w-0 truncate text-start text-n-slate-10">
              {{ t('FUNCTION_SEARCH.BUTTON') }}
            </span>
          </button>
          <FunctionSearchDialog
            ref="functionSearchRef"
            :entries="functionEntries"
          />
          <ComposeConversation align="start">
            <template #trigger="{ isOpen }">
              <Button
                icon="i-lucide-message-square-plus"
                color="slate"
                size="sm"
                class="dark:hover:!bg-n-slate-9/30 !h-7 !outline-n-weak !text-n-slate-11"
                :class="{ '!bg-n-alpha-2 dark:!bg-n-slate-9/30': isOpen }"
              />
            </template>
          </ComposeConversation>
        </div>
      </section>
      <nav
        class="grid content-start overflow-y-scroll flex-grow gap-2 pb-5 no-scrollbar min-w-0 px-2"
      >
        <h2
          v-if="!isMobile && shownSection"
          class="px-1.5 m-0 text-heading-3 text-n-slate-12"
        >
          {{ t(`SIDEBAR_SECTIONS.${shownSection.key}`) }}
        </h2>
        <ul class="flex flex-col gap-1 m-0 list-none min-w-0">
          <template v-if="isMobile">
            <SidebarSection
              v-for="section in sidebarSections"
              :key="section.key"
              :section-key="section.key"
              :color="section.color"
              :groups="section.groups"
              :is-open="openSection === section.key"
              @toggle="toggleSection(section.key)"
            />
            <SidebarPhoneShortcut v-if="hasSoftphone" :collapsed="false" />
          </template>
          <SidebarSection
            v-else-if="shownSection"
            :key="shownSection.key"
            :section-key="shownSection.key"
            :color="shownSection.color"
            :groups="shownSection.groups"
            flat
          />
        </ul>
      </nav>
      <section
        class="flex relative flex-col flex-shrink-0 gap-1 justify-between items-center"
      >
        <div
          class="pointer-events-none absolute inset-x-0 -top-[1.938rem] h-8 bg-gradient-to-t from-n-sidebar to-transparent"
        />
        <SidebarChangelogCard
          v-if="isOnChatwootCloud && !isACustomBrandedInstance"
        />
        <SidebarQuickToggles />
        <div
          v-if="isMobile"
          class="px-1 py-1.5 flex-shrink-0 flex w-full z-50 gap-2 items-center justify-between border-t border-n-weak"
        >
          <SidebarProfileMenu
            @open-key-shortcut-modal="emit('openKeyShortcutModal')"
          />
        </div>
      </section>
      <!-- Resize Handle (desktop only): dragging it narrow closes the panel -->
      <div
        v-if="!isPeeking"
        class="hidden md:block absolute top-0 h-full w-1 cursor-col-resize z-40 ltr:right-0 rtl:left-0 group"
        @mousedown="onResizeStart"
        @touchstart="onResizeStart"
        @dblclick="onResizeHandleDoubleClick"
      >
        <div
          class="absolute top-0 h-full w-px ltr:right-0 rtl:left-0 bg-transparent group-hover:bg-n-brand transition-colors"
          :class="{ 'bg-n-brand': isResizing }"
        />
      </div>
    </div>
  </aside>
</template>
