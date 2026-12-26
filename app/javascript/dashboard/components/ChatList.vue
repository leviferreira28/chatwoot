<script setup>
import { ref, unref, provide, computed, watch, onMounted, nextTick } from 'vue';
import { until } from '@vueuse/core';
import NextButton from 'dashboard/components-next/button/Button.vue';
import { useStore } from 'vuex';
import { useRouter, useRoute } from 'vue-router';
import {
  useMapGetter,
  useFunctionGetter,
} from 'dashboard/composables/store.js';

import ChatListHeader from './ChatListHeader.vue';
import ConversationList from './ConversationList.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import ConversationFilter from 'next/filter/ConversationFilter.vue';
import SaveCustomView from 'next/filter/SaveCustomView.vue';
import ChatTypeTabs from './widgets/ChatTypeTabs.vue';
import ListQuickActions from './widgets/ListQuickActions.vue';
import { conversationHold } from 'dashboard/helper/conversationHold';
import { conversationCallback } from 'dashboard/helper/conversationCallback';
import BulkMessageDialog from './widgets/conversation/tools/BulkMessageDialog.vue';
import InboxMigrationDialog from 'dashboard/components-next/inboxMigration/InboxMigrationDialog.vue';
import HoldConversationDialog from './widgets/conversation/tools/HoldConversationDialog.vue';
import DeleteCustomViews from 'dashboard/routes/dashboard/customviews/DeleteCustomViews.vue';
import ConversationBulkActions from './widgets/conversation/conversationBulkActions/Index.vue';
import TeleportWithDirection from 'dashboard/components-next/TeleportWithDirection.vue';
import ConversationResolveAttributesModal from 'dashboard/components-next/ConversationWorkflow/ConversationResolveAttributesModal.vue';

import { useUISettings } from 'dashboard/composables/useUISettings';
import { useAlert } from 'dashboard/composables';
import { useBulkActions } from 'dashboard/composables/chatlist/useBulkActions';
import { useConversationStatsRefetch } from 'dashboard/composables/chatlist/useConversationStatsRefetch';
import { useStatusCounts } from 'dashboard/composables/chatlist/useStatusCounts';
import { useFilter } from 'shared/composables/useFilter';
import { useTrack } from 'dashboard/composables';
import { useI18n } from 'vue-i18n';
import {
  useCamelCase,
  useSnakeCase,
} from 'dashboard/composables/useTransformKeys';
import { useEmitter } from 'dashboard/composables/emitter';
import {
  CMD_MARK_UNREAD,
  CMD_SWITCH_TAB,
} from 'dashboard/helper/commandbar/events';
import { useConversationRequiredAttributes } from 'dashboard/composables/useConversationRequiredAttributes';

import { emitter } from 'shared/helpers/mitt';

import wootConstants from 'dashboard/constants/globals';
import advancedFilterOptions from './widgets/conversation/advancedFilterItems';
import filterQueryGenerator from '../helper/filterQueryGenerator.js';
import { parseRouteFilters } from 'dashboard/helper/validations';
import languages from 'dashboard/components/widgets/conversation/advancedFilterItems/languages';
import countries from 'shared/constants/countries';
import { generateValuesForEditCustomViews } from 'dashboard/helper/customViewsHelper';
import { useConversationRoutePath } from 'dashboard/composables/useConversationRoutePath';
import { useReturnToQueue } from 'dashboard/composables/useReturnToQueue';
import {
  getUserPermissions,
  filterItemsByPermission,
} from 'dashboard/helper/permissionsHelper.js';
import { createFiltersMatcher } from '../store/modules/conversations/helpers/filterHelpers';
import {
  isLastMessageSort,
  sortComparator,
} from '../store/modules/conversations/helpers';
import { CONVERSATION_EVENTS } from '../helper/AnalyticsHelper/events';
import { ASSIGNEE_TYPE_TAB_PERMISSIONS } from 'dashboard/constants/permissions.js';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import CloseConversationDialog from './widgets/conversation/CloseConversationDialog.vue';
import {
  CLOSED_TAB,
  closedConversationsLimit,
} from 'dashboard/helper/closedConversations';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import { useConversationFolders } from 'dashboard/composables/useConversationFolders';
import { useTeamView } from 'dashboard/composables/useTeamView';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import ConversationScopeFilter from './widgets/ConversationScopeFilter.vue';
import { matchesQuickSearch } from 'dashboard/helper/conversationQuickSearch';
import {
  useConversationMarks,
  sortPinnedFirst,
} from 'dashboard/composables/useConversationMarks';

const props = defineProps({
  conversationInbox: { type: [String, Number], default: 0 },
  teamId: { type: [String, Number], default: 0 },
  label: { type: String, default: '' },
  conversationType: { type: String, default: '' },
  foldersId: { type: [String, Number], default: 0 },
  // One of "Minhas pastas"
  kzFolderId: { type: [String, Number], default: 0 },
  showConversationList: { default: true, type: Boolean },
  isOnExpandedLayout: { default: false, type: Boolean },
});

const emit = defineEmits(['conversationLoad']);
const { uiSettings } = useUISettings();
const { t } = useI18n();
const router = useRouter();
const route = useRoute();
const store = useStore();
const { pinnedIds, starredIds } = useConversationMarks();
const showOnlyStarred = ref(false);
const { buildConversationPath, buildConversationListPath } =
  useConversationRoutePath();

const resolveAttributesModalRef = ref(null);

// Pseudo tab of the list: pending conversations of every assignee
const AUTOMATION_TAB = 'automation';

const activeAssigneeTab = ref(wootConstants.ASSIGNEE_TYPE.ME);
const activeStatus = ref(wootConstants.STATUS_TYPE.OPEN);
const sortOptions = useMapGetter('getConversationSortOptions');
const accountUIFlags = useMapGetter('accounts/getUIFlags');
const activeSortBy = ref(wootConstants.DEFAULT_SORT_BY);
const showAdvancedFilters = ref(false);
// chatsOnView is to store the chats that are currently visible on the screen,
// which mirrors the conversationList.
const chatsOnView = ref([]);
const foldersQuery = useMapGetter('getAppliedConversationFiltersQuery');
const showAddFoldersModal = ref(false);
const showDeleteFoldersModal = ref(false);
const appliedFilter = ref([]);
const advancedFilterTypes = ref(
  advancedFilterOptions.map(filter => ({
    ...filter,
    attributeName: t(`FILTER.ATTRIBUTES.${filter.attributeI18nKey}`),
  }))
);

const currentUser = useMapGetter('getCurrentUser');
const chatLists = useMapGetter('getFilteredConversations');
const mineChatsList = useMapGetter('getMineChats');
const allChatList = useMapGetter('getAllStatusChats');
const unAssignedChatsList = useMapGetter('getUnAssignedChats');
const participatingChatsList = useMapGetter('getParticipatingChats');
const chatListLoading = useMapGetter('getChatListLoadingStatus');
const activeInbox = useMapGetter('getSelectedInbox');
const conversationStats = useMapGetter('conversationStats/getStats');
const appliedFilters = useMapGetter('getAppliedConversationFiltersV2');
const appliedContactFilter = useMapGetter('getAppliedContactFilter');
const folders = useMapGetter('customViews/getConversationCustomViews');
const agentList = useMapGetter('agents/getAgents');
const teamsList = useMapGetter('teams/getTeams');
const inboxesList = useMapGetter('inboxes/getInboxes');
const campaigns = useMapGetter('campaigns/getAllCampaigns');
const labels = useMapGetter('labels/getLabels');
const currentAccountId = useMapGetter('getCurrentAccountId');
const getAccount = useMapGetter('accounts/getAccount');
const closedLimit = computed(() =>
  closedConversationsLimit(getAccount.value(currentAccountId.value))
);
// We can't useFunctionGetter here since it needs to be called on setup?
const getTeamFn = useMapGetter('teams/getTeam');
const getConversationById = useMapGetter('getConversationById');

const {
  selectedConversations,
  selectedInboxes,
  selectConversation,
  deSelectConversation,
  selectAllConversations,
  resetBulkActions,
  isConversationSelected,
  onAssignAgent,
  onAssignLabels,
  onRemoveLabels,
} = useBulkActions();

const {
  initializeStatusAndAssigneeFilterToModal,
  initializeInboxTeamAndLabelFilterToModal,
} = useFilter({
  filteri18nKey: 'FILTER',
  attributeModel: 'conversation_attribute',
});

const { checkMissingAttributes } = useConversationRequiredAttributes();

// computed

const hasAppliedFilters = computed(() => {
  return appliedFilters.value.length !== 0;
});

const activeFolder = computed(() => {
  if (props.foldersId) {
    const activeView = folders.value.filter(
      view => view.id === Number(props.foldersId)
    );
    const [firstValue] = activeView;
    return firstValue;
  }
  return undefined;
});

const getContact = useMapGetter('contacts/getContact');
const folderContactId = useMapGetter('customViews/getActiveFolderContactId');

const activeFolderName = computed(() => {
  return activeFolder.value?.name;
});

const hasActiveFolders = computed(() => {
  return Boolean(activeFolder.value && props.foldersId !== 0);
});

const hasAppliedFiltersOrActiveFolders = computed(() => {
  return hasAppliedFilters.value || hasActiveFolders.value;
});

const currentUserDetails = computed(() => {
  const { id, name } = currentUser.value;
  return { id, name };
});

const userPermissions = computed(() => {
  return getUserPermissions(currentUser.value, currentAccountId.value);
});

const isAutomationTabActive = computed(
  () =>
    activeStatus.value === wootConstants.STATUS_TYPE.PENDING &&
    activeAssigneeTab.value === wootConstants.ASSIGNEE_TYPE.ALL
);

const { canSeeTeamView, showTeamConversations } = useTeamView();

// "Encerrados" in the menu: the list shows the latest resolved conversations, without tabs
const isClosedView = computed(
  () => props.conversationType === wootConstants.CONVERSATION_TYPE.CLOSED
);

// "Ver todos" (supervisors): Andamento lists the colleagues' conversations too, those the
// supervisor can see (the teams' channels). Off by default, and again on every page load.
const isTeamViewActive = computed(
  () =>
    showTeamConversations.value &&
    activeStatus.value === wootConstants.STATUS_TYPE.OPEN &&
    activeAssigneeTab.value === wootConstants.ASSIGNEE_TYPE.ALL
);

// The latest resolved conversations of everyone, up to the account limit
const isClosedTabActive = computed(
  () =>
    activeStatus.value === wootConstants.STATUS_TYPE.RESOLVED &&
    activeAssigneeTab.value === wootConstants.ASSIGNEE_TYPE.ALL
);

// "Automação" and "Fechados" count other statuses (pending, resolved), so while they are
// open "Andamento" and "Espera" keep the last counts of the open conversations
// Counts of the other status tabs, for the same channel and team, so every tab shows its
// number without being opened: Andamento/Espera (open) and Automação (pending)
const statusCountFilters = computed(() => ({
  inboxId: props.conversationInbox || undefined,
  teamId: props.teamId || undefined,
}));
const { counts: openStatusCounts } = useStatusCounts({
  status: wootConstants.STATUS_TYPE.OPEN,
  filters: statusCountFilters,
  changes: conversationStats,
});
const { counts: pendingStatusCounts } = useStatusCounts({
  status: wootConstants.STATUS_TYPE.PENDING,
  filters: statusCountFilters,
  changes: conversationStats,
});

const assigneeTabItems = computed(() => {
  const counts =
    isAutomationTabActive.value || isClosedTabActive.value
      ? openStatusCounts.value
      : conversationStats.value;
  return filterItemsByPermission(
    ASSIGNEE_TYPE_TAB_PERMISSIONS,
    userPermissions.value,
    item => item.permissions
  ).map(({ key, count: countKey }) => ({
    key,
    name: t(`CHAT_LIST.ASSIGNEE_TYPE_TABS.${key}`),
    count: counts[countKey] || 0,
  }));
});

const openCounts = computed(() =>
  isAutomationTabActive.value || isClosedTabActive.value
    ? openStatusCounts.value
    : conversationStats.value
);
// Andamento with "Ver todos": every open conversation that has an agent
const assignedCount = computed(() =>
  Math.max(
    0,
    (openCounts.value.allCount || 0) - (openCounts.value.unAssignedCount || 0)
  )
);
// The list's own filters (channel, team, label) on the open conversations
const openFilters = computed(() => ({
  inboxId: props.conversationInbox || undefined,
  teamId: props.teamId || undefined,
  labels: props.label ? [props.label] : undefined,
  status: wootConstants.STATUS_TYPE.OPEN,
}));
const hasUnreadInProgress = computed(() =>
  mineChatsList
    .value(openFilters.value)
    .some(conversation => conversation.unread_count > 0)
);
// How long the oldest customer in Espera has waited, when Espera's conversations are loaded
const waitingTitle = computed(() => {
  const since = unAssignedChatsList
    .value(openFilters.value)
    .map(conversation => conversation.waiting_since || conversation.created_at)
    .filter(Boolean);
  if (!since.length) return '';
  const minutes = Math.max(
    0,
    Math.floor((Date.now() / 1000 - Math.min(...since)) / 60)
  );
  return minutes >= 60
    ? t('CHAT_LIST.WAITING_OLDEST_HOURS', {
        hours: Math.floor(minutes / 60),
        minutes: minutes % 60,
      })
    : t('CHAT_LIST.WAITING_OLDEST', { minutes });
});

// The list's tabs: Andamento, Espera and Automação (every pending conversation, the ones still
// with the bot or the AI). Espera stands out while customers wait to be taken; Andamento shows
// a green dot while one of its conversations has an unread message.
const chatTypeTabItems = computed(() => {
  const items = assigneeTabItems.value;
  if (!items.some(item => item.key === wootConstants.ASSIGNEE_TYPE.ALL)) {
    return items;
  }
  const tabs = items
    .filter(item => item.key !== wootConstants.ASSIGNEE_TYPE.ALL)
    .map(item => {
      if (item.key === wootConstants.ASSIGNEE_TYPE.UNASSIGNED) {
        return { ...item, tone: 'waiting', title: waitingTitle.value };
      }
      if (item.key === wootConstants.ASSIGNEE_TYPE.ME) {
        return {
          ...item,
          count: isTeamViewActive.value ? assignedCount.value : item.count,
          tone: hasUnreadInProgress.value ? 'unread' : 'default',
        };
      }
      return item;
    });
  return [
    ...tabs,
    {
      key: AUTOMATION_TAB,
      name: t('CHAT_LIST.ASSIGNEE_TYPE_TABS.automation'),
      count: isAutomationTabActive.value
        ? conversationStats.value.allCount
        : pendingStatusCounts.value.allCount,
    },
  ];
});

const activeChatTypeTab = computed(() => {
  if (isAutomationTabActive.value) return AUTOMATION_TAB;
  if (isTeamViewActive.value) return wootConstants.ASSIGNEE_TYPE.ME;
  return activeAssigneeTab.value;
});

// Like ZPRO, every card shows who took the conversation
const showAssigneeInConversationCard = computed(() => true);

const currentPageFilterKey = computed(() => {
  return hasAppliedFiltersOrActiveFolders.value
    ? 'appliedFilters'
    : activeAssigneeTab.value;
});

const inbox = useFunctionGetter('inboxes/getInbox', activeInbox);
const currentPage = useFunctionGetter(
  'conversationPage/getCurrentPageFilter',
  activeAssigneeTab
);
const currentFiltersPage = useFunctionGetter(
  'conversationPage/getCurrentPageFilter',
  currentPageFilterKey
);
const hasCurrentPageEndReached = useFunctionGetter(
  'conversationPage/getHasEndReached',
  currentPageFilterKey
);

const conversationCustomAttributes = useFunctionGetter(
  'attributes/getAttributesByModel',
  'conversation_attribute'
);

const activeAssigneeTabCount = computed(() => {
  const count = assigneeTabItems.value.find(
    item => item.key === activeAssigneeTab.value
  ).count;
  return count;
});

const conversationListPagination = computed(() => {
  const conversationsPerPage = 25;
  const hasChatsOnView =
    chatsOnView.value &&
    Array.isArray(chatsOnView.value) &&
    !chatsOnView.value.length;
  const isNoFiltersOrFoldersAndChatListNotEmpty =
    !hasAppliedFiltersOrActiveFolders.value && hasChatsOnView;
  const isUnderPerPage =
    chatsOnView.value.length < conversationsPerPage &&
    activeAssigneeTabCount.value < conversationsPerPage &&
    activeAssigneeTabCount.value > chatsOnView.value.length;

  if (isNoFiltersOrFoldersAndChatListNotEmpty && isUnderPerPage) {
    return 1;
  }

  return currentPage.value + 1;
});

const conversationFilters = computed(() => {
  return {
    inboxId: props.conversationInbox ? props.conversationInbox : undefined,
    assigneeType: activeAssigneeTab.value,
    status: activeStatus.value,
    sortBy: activeSortBy.value,
    page: conversationListPagination.value,
    labels: props.label ? [props.label] : undefined,
    teamId: props.teamId || undefined,
    conversationType: isClosedView.value
      ? undefined
      : props.conversationType || undefined,
    folderId: props.kzFolderId || undefined,
  };
});

// "Minhas pastas": the folder's conversations, by display id
const {
  findFolder: findKzFolder,
  loadOnce: loadKzFolders,
  addConversations: addToKzFolder,
  removeConversations: removeFromKzFolder,
} = useConversationFolders();
const activeKzFolder = computed(() =>
  props.kzFolderId ? findKzFolder(props.kzFolderId) : null
);

const activeTeam = computed(() => {
  if (props.teamId) {
    return getTeamFn.value(props.teamId);
  }
  return {};
});

const pageTitle = computed(() => {
  if (hasAppliedFilters.value) {
    return t('CHAT_LIST.TAB_HEADING');
  }
  if (activeKzFolder.value) {
    return activeKzFolder.value.name;
  }
  if (inbox.value.name) {
    return inbox.value.name;
  }
  if (activeTeam.value.name) {
    return activeTeam.value.name;
  }
  if (props.label) {
    return `#${props.label}`;
  }
  if (props.conversationType === wootConstants.CONVERSATION_TYPE.MENTION) {
    return t('CHAT_LIST.MENTION_HEADING');
  }
  if (
    props.conversationType === wootConstants.CONVERSATION_TYPE.PARTICIPATING
  ) {
    return t('CONVERSATION_PARTICIPANTS.SIDEBAR_MENU_TITLE');
  }
  if (props.conversationType === wootConstants.CONVERSATION_TYPE.UNATTENDED) {
    return t('CHAT_LIST.UNATTENDED_HEADING');
  }
  if (isClosedView.value) {
    return t('CHAT_LIST.CLOSED_HEADING');
  }
  if (hasActiveFolders.value) {
    return activeFolder.value.name;
  }
  return t('CHAT_LIST.TAB_HEADING');
});

function filterByAssigneeTab(conversations) {
  if (activeAssigneeTab.value === wootConstants.ASSIGNEE_TYPE.ME) {
    return conversations.filter(
      c => c.meta?.assignee?.id === currentUser.value?.id
    );
  }
  if (activeAssigneeTab.value === wootConstants.ASSIGNEE_TYPE.UNASSIGNED) {
    return conversations.filter(c => !c.meta?.assignee);
  }
  return [...conversations];
}

// The search box above the list: by name or number, among the conversations in it
const quickSearch = ref('');

// "Atendimentos em espera" shortcut above the list
const showOnlyOnHold = ref(false);
// "Retorno pendente" shortcut, and the bulk message dialog
const showOnlyCallback = ref(false);
const bulkMessageDialogRef = ref(null);
const inboxMigrationDialogRef = ref(null);

const conversationList = computed(() => {
  let localConversationList = [];

  if (!hasAppliedFiltersOrActiveFolders.value) {
    const filters = conversationFilters.value;
    if (
      props.conversationType === wootConstants.CONVERSATION_TYPE.PARTICIPATING
    ) {
      localConversationList = filterByAssigneeTab(
        participatingChatsList.value(filters)
      );
    } else if (activeAssigneeTab.value === 'me') {
      localConversationList = [...mineChatsList.value(filters)];
    } else if (activeAssigneeTab.value === 'unassigned') {
      localConversationList = [...unAssignedChatsList.value(filters)];
    } else if (isTeamViewActive.value) {
      localConversationList = allChatList
        .value(filters)
        .filter(conversation => conversation.meta?.assignee);
    } else {
      localConversationList = [...allChatList.value(filters)];
    }
  } else {
    localConversationList = [...chatLists.value];
  }

  if (activeFolder.value) {
    const { payload } = activeFolder.value.query;
    localConversationList = localConversationList.filter(
      createFiltersMatcher(payload)
    );
  }

  if (
    !hasAppliedFiltersOrActiveFolders.value &&
    (activeSortBy.value === wootConstants.SORT_BY_TYPE.UNREAD ||
      isLastMessageSort(activeSortBy.value))
  ) {
    localConversationList.sort((a, b) =>
      sortComparator(a, b, activeSortBy.value)
    );
  }

  if (props.kzFolderId) {
    const folderIds = activeKzFolder.value?.conversation_ids || [];
    localConversationList = localConversationList.filter(conversation =>
      folderIds.includes(conversation.id)
    );
  }

  if (showOnlyOnHold.value) {
    localConversationList = localConversationList.filter(conversation =>
      conversationHold(conversation)
    );
  }

  if (showOnlyCallback.value) {
    localConversationList = localConversationList.filter(conversation =>
      conversationCallback(conversation)
    );
  }

  if (showOnlyStarred.value) {
    localConversationList = localConversationList.filter(conversation =>
      starredIds.value.includes(conversation.id)
    );
  }

  if (quickSearch.value.trim()) {
    localConversationList = localConversationList.filter(conversation =>
      matchesQuickSearch(conversation, quickSearch.value)
    );
  }

  if (isClosedTabActive.value) {
    localConversationList = localConversationList.slice(0, closedLimit.value);
  }

  return sortPinnedFirst(localConversationList, pinnedIds.value);
});

const showEndOfListMessage = computed(() => {
  return !!(
    conversationList.value.length &&
    hasCurrentPageEndReached.value &&
    !chatListLoading.value
  );
});

const allConversationsSelected = computed(() => {
  return (
    conversationList.value.length === selectedConversations.value.length &&
    conversationList.value.every(el =>
      selectedConversations.value.includes(el.id)
    )
  );
});

const uniqueInboxes = computed(() => {
  return [...new Set(selectedInboxes.value)];
});

// ---------------------- Methods -----------------------
function setFiltersFromUISettings() {
  const { conversations_filter_by: filterBy = {} } = uiSettings.value;
  const { status, order_by: orderBy } = filterBy;
  activeStatus.value = status || wootConstants.STATUS_TYPE.OPEN;
  activeSortBy.value = sortOptions.value.includes(orderBy)
    ? orderBy
    : wootConstants.DEFAULT_SORT_BY;
}

function emitConversationLoaded() {
  emit('conversationLoad');
}

function fetchFilteredConversations(payload) {
  payload = useSnakeCase(payload);
  let page = currentFiltersPage.value + 1;
  store
    .dispatch('fetchFilteredConversations', {
      queryData: filterQueryGenerator(payload),
      page,
      sortBy: activeSortBy.value,
    })
    .catch(() => useAlert(t('CHAT_LIST.FETCH_ERROR')))
    // emit even on failure so a deep-linked conversation still loads via
    // fetchConversationIfUnavailable
    .finally(emitConversationLoaded);

  showAdvancedFilters.value = false;
}

function fetchSavedFilteredConversations(payload) {
  payload = useSnakeCase(payload);
  let page = currentFiltersPage.value + 1;
  store
    .dispatch('fetchFilteredConversations', {
      queryData: payload,
      page,
      sortBy: activeSortBy.value,
    })
    .catch(() => useAlert(t('CHAT_LIST.FETCH_ERROR')))
    .finally(emitConversationLoaded);
}

function onApplyFilter(payload) {
  payload = useSnakeCase(payload);
  showAdvancedFilters.value = false;
  store
    .dispatch('applyConversationFilters', { filters: payload })
    .catch(() => useAlert(t('CHAT_LIST.FETCH_ERROR')))
    .finally(emitConversationLoaded);
}

function applyRouteFilters() {
  const { filters: serializedFilters, ...query } = route.query;
  if (!serializedFilters) return false;

  router.replace({ query });
  const filters = parseRouteFilters(serializedFilters);
  if (!filters) return false;

  store.dispatch('setConversationFilters', filters);
  onApplyFilter(filters);
  return true;
}

function closeAdvanceFiltersModal() {
  showAdvancedFilters.value = false;
  appliedFilter.value = [];
}

function onUpdateSavedFilter(payload, folderName) {
  const transformedPayload = useSnakeCase(payload);
  const payloadData = {
    ...unref(activeFolder),
    name: unref(folderName),
    query: filterQueryGenerator(transformedPayload),
  };
  store.dispatch('customViews/update', payloadData);
  closeAdvanceFiltersModal();
}

function onClickOpenAddFoldersModal() {
  showAddFoldersModal.value = true;
}

function onCloseAddFoldersModal() {
  showAddFoldersModal.value = false;
}

function onClickOpenDeleteFoldersModal() {
  showDeleteFoldersModal.value = true;
}

function onCloseDeleteFoldersModal() {
  showDeleteFoldersModal.value = false;
}

function setParamsForEditFolderModal() {
  // Here we are setting the params for edit folder modal to show the existing values.

  // For agent, team, inboxes,and campaigns we get only the id's from the query.
  // So we are mapping the id's to the actual values.

  // For labels we get the name of the label from the query.
  // If we delete the label from the label list then we will not be able to show the label name.

  // For custom attributes we get only attribute key.
  // So we are mapping it to find the input type of the attribute to show in the edit folder modal.
  return {
    agents: agentList.value,
    teams: teamsList.value,
    inboxes: inboxesList.value,
    labels: labels.value,
    campaigns: campaigns.value,
    contacts: [getContact.value(folderContactId.value)],
    languages: languages,
    countries: countries,
    priority: [
      { id: 'low', name: t('CONVERSATION.PRIORITY.OPTIONS.LOW') },
      { id: 'medium', name: t('CONVERSATION.PRIORITY.OPTIONS.MEDIUM') },
      { id: 'high', name: t('CONVERSATION.PRIORITY.OPTIONS.HIGH') },
      { id: 'urgent', name: t('CONVERSATION.PRIORITY.OPTIONS.URGENT') },
    ],
    filterTypes: advancedFilterTypes.value,
    allCustomAttributes: conversationCustomAttributes.value,
  };
}

function initializeExistingFilterToModal() {
  const statusFilter = initializeStatusAndAssigneeFilterToModal(
    activeStatus.value,
    currentUserDetails.value,
    activeAssigneeTab.value
  );
  // TODO: Remove the usage of useCamelCase after migrating useFilter to camelcase
  if (statusFilter) {
    appliedFilter.value = [...appliedFilter.value, useCamelCase(statusFilter)];
  }

  // TODO: Remove the usage of useCamelCase after migrating useFilter to camelcase
  const otherFilters = initializeInboxTeamAndLabelFilterToModal(
    props.conversationInbox,
    inbox.value,
    props.teamId,
    activeTeam.value,
    props.label
  ).map(useCamelCase);

  appliedFilter.value = [...appliedFilter.value, ...otherFilters];
}

function initializeFolderToFilterModal(newActiveFolder) {
  // Here we are setting the params for edit folder modal.
  //  To show the existing values. when we click on edit folder button.

  // Here we get the query from the active folder.
  // And we are mapping the query to the actual values.
  // To show in the edit folder modal by the help of generateValuesForEditCustomViews helper.
  const query = unref(newActiveFolder)?.query?.payload;
  if (!Array.isArray(query)) return;

  const newFilters = query.map(filter => {
    const transformed = useCamelCase(filter);
    const values = Array.isArray(transformed.values)
      ? generateValuesForEditCustomViews(
          useSnakeCase(filter),
          setParamsForEditFolderModal()
        )
      : [];

    return {
      attributeKey: transformed.attributeKey,
      timezone: transformed.timezone,
      attributeModel: transformed.attributeModel,
      customAttributeType: transformed.customAttributeType,
      filterOperator: transformed.filterOperator,
      queryOperator: transformed.queryOperator ?? 'and',
      values,
    };
  });

  appliedFilter.value = [...appliedFilter.value, ...newFilters];
}

function initalizeAppliedFiltersToModal() {
  appliedFilter.value = [...appliedFilters.value];
}

function onToggleAdvanceFiltersModal() {
  if (showAdvancedFilters.value === true) {
    closeAdvanceFiltersModal();
    return;
  }

  if (!hasAppliedFilters.value && !hasActiveFolders.value) {
    initializeExistingFilterToModal();
  }
  if (hasActiveFolders.value) {
    initializeFolderToFilterModal(activeFolder.value);
  }
  if (hasAppliedFilters.value) {
    initalizeAppliedFiltersToModal();
  }

  showAdvancedFilters.value = true;
}

function fetchConversations() {
  store.dispatch('updateChatListFilters', conversationFilters.value);
  store.dispatch('fetchAllConversations').then(emitConversationLoaded);
}

function resetAndFetchData() {
  appliedFilter.value = [];
  resetBulkActions();
  store.dispatch('conversationPage/reset');
  store.dispatch('emptyAllConversations');
  store.dispatch('clearConversationFilters');
  if (hasActiveFolders.value) {
    const payload = activeFolder.value.query;
    fetchSavedFilteredConversations(payload);
  }
  if (props.foldersId) {
    return;
  }
  fetchConversations();
}

// Leaving a contact's history lands on its latest conversation; the expanded list has no open thread.
function resetFilters() {
  const latestConversation =
    appliedContactFilter.value &&
    !props.isOnExpandedLayout &&
    chatLists.value[0];
  if (latestConversation) {
    router.push(buildConversationPath(latestConversation.id));
  }
  resetAndFetchData();
}

function loadMoreConversations() {
  if (hasCurrentPageEndReached.value || chatListLoading.value) {
    return;
  }
  if (
    isClosedTabActive.value &&
    chatsOnView.value.length >= closedLimit.value
  ) {
    return;
  }

  if (!hasAppliedFiltersOrActiveFolders.value) {
    fetchConversations();
  } else if (hasActiveFolders.value) {
    const payload = activeFolder.value.query;
    fetchSavedFilteredConversations(payload);
  } else if (hasAppliedFilters.value) {
    fetchFilteredConversations(appliedFilters.value);
  }
}

function updateAssigneeTab(selectedTab) {
  if (activeAssigneeTab.value !== selectedTab) {
    resetBulkActions();
    emitter.emit('clearSearchInput');
    activeAssigneeTab.value = selectedTab;
    if (!currentPage.value) {
      fetchConversations();
    } else {
      store.dispatch('invalidateConversationListRequests');
      store.dispatch('updateChatListFilters', conversationFilters.value);
    }
  }
}

const STATUS_TABS = {
  [AUTOMATION_TAB]: wootConstants.STATUS_TYPE.PENDING,
  [CLOSED_TAB]: wootConstants.STATUS_TYPE.RESOLVED,
};

function onChatTypeTabChange(selectedTab) {
  if (
    selectedTab === wootConstants.ASSIGNEE_TYPE.ME &&
    showTeamConversations.value
  ) {
    activeAssigneeTab.value = wootConstants.ASSIGNEE_TYPE.ALL;
    activeStatus.value = wootConstants.STATUS_TYPE.OPEN;
    resetAndFetchData();
    return;
  }
  if (STATUS_TABS[selectedTab]) {
    activeAssigneeTab.value = wootConstants.ASSIGNEE_TYPE.ALL;
    activeStatus.value = STATUS_TABS[selectedTab];
    resetAndFetchData();
    return;
  }
  if (
    isAutomationTabActive.value ||
    isClosedTabActive.value ||
    isTeamViewActive.value
  ) {
    activeAssigneeTab.value = selectedTab;
    activeStatus.value = wootConstants.STATUS_TYPE.OPEN;
    resetAndFetchData();
    return;
  }
  updateAssigneeTab(selectedTab);
}

function onBasicFilterChange(value, type) {
  if (type === 'status') {
    activeStatus.value = value;
  } else {
    activeSortBy.value = value;
  }

  if (type === 'sort' && hasAppliedFiltersOrActiveFolders.value) {
    resetBulkActions();
    store.dispatch('conversationPage/reset');
    store.dispatch('emptyAllConversations');

    if (hasActiveFolders.value) {
      fetchSavedFilteredConversations(activeFolder.value.query);
    } else {
      fetchFilteredConversations(appliedFilters.value);
    }
    return;
  }

  resetAndFetchData();
}

function openLastSavedItemInFolder() {
  const lastItemOfFolder = folders.value[folders.value.length - 1];
  const lastItemId = lastItemOfFolder.id;
  router.push({
    name: 'folder_conversations',
    params: { id: lastItemId },
  });
}

function openLastItemAfterDeleteInFolder() {
  if (folders.value.length > 0) {
    openLastSavedItemInFolder();
  } else {
    router.push({ name: 'home' });
    fetchConversations();
  }
}

function redirectToConversationList() {
  router.push(buildConversationListPath());
}

async function assignPriority(priority, conversationId = null) {
  store.dispatch('setCurrentChatPriority', {
    priority,
    conversationId,
  });
  store.dispatch('assignPriority', { conversationId, priority }).then(() => {
    useTrack(CONVERSATION_EVENTS.CHANGE_PRIORITY, {
      newValue: priority,
      from: 'Context menu',
    });
    useAlert(
      t('CONVERSATION.PRIORITY.CHANGE_PRIORITY.SUCCESSFUL', {
        priority,
        conversationId,
      })
    );
  });
}

async function markAsUnread(conversationId) {
  try {
    await store.dispatch('markMessagesUnread', {
      id: conversationId,
    });
    redirectToConversationList();
  } catch (error) {
    // Ignore error
  }
}
async function markAsRead(conversationId) {
  try {
    await store.dispatch('markMessagesRead', {
      id: conversationId,
    });
  } catch (error) {
    // Ignore error
  }
}

async function onAssignTeam(team, conversationId = null) {
  try {
    await store.dispatch('assignTeam', {
      conversationId,
      teamId: team.id,
    });
    useAlert(
      t('CONVERSATION.CARD_CONTEXT_MENU.API.TEAM_ASSIGNMENT.SUCCESFUL', {
        team: team.name,
        conversationId,
      })
    );
  } catch (error) {
    useAlert(t('CONVERSATION.CARD_CONTEXT_MENU.API.TEAM_ASSIGNMENT.FAILED'));
  }
}

function toggleConversationStatus(
  conversationId,
  status,
  snoozedUntil,
  customAttributes = null
) {
  const payload = {
    conversationId,
    status,
    snoozedUntil,
  };

  if (customAttributes) {
    payload.customAttributes = customAttributes;
  }

  store.dispatch('toggleStatus', payload).then(() => {
    useAlert(t('CONVERSATION.CHANGE_STATUS'));
  });
}

// "Deixar pendente" returns the conversation to the queue of its original team, asking
// the reason when it leaves an agent (ReturnToQueueDialog)
const { requestReturn } = useReturnToQueue();
function returnToQueue(conversationId) {
  requestReturn(getConversationById.value(conversationId));
}

function handleResolveConversation(conversationId, status, snoozedUntil) {
  if (status === wootConstants.STATUS_TYPE.PENDING) {
    returnToQueue(conversationId);
    return;
  }
  if (status !== wootConstants.STATUS_TYPE.RESOLVED) {
    toggleConversationStatus(conversationId, status, snoozedUntil);
    return;
  }

  // Check for required attributes before resolving
  const conversation = getConversationById.value(conversationId);
  const currentCustomAttributes = conversation?.custom_attributes || {};
  const { hasMissing, missing } = checkMissingAttributes(
    currentCustomAttributes
  );

  if (hasMissing) {
    // Pass conversation context through the modal's API
    const conversationContext = {
      id: conversationId,
      snoozedUntil,
    };
    resolveAttributesModalRef.value?.open(
      missing,
      currentCustomAttributes,
      conversationContext
    );
  } else {
    toggleConversationStatus(conversationId, status, snoozedUntil);
  }
}

function handleResolveWithAttributes({ attributes, context }) {
  if (context) {
    const existingConversation = getConversationById.value(context.id);
    const currentCustomAttributes =
      existingConversation?.custom_attributes || {};
    const mergedAttributes = { ...currentCustomAttributes, ...attributes };

    toggleConversationStatus(
      context.id,
      wootConstants.STATUS_TYPE.RESOLVED,
      context.snoozedUntil,
      mergedAttributes
    );
  }
}

function allSelectedConversationsStatus(status) {
  if (!selectedConversations.value.length) return false;
  return selectedConversations.value.every(item => {
    return getConversationById.value(item)?.status === status;
  });
}

function toggleSelectAll(check) {
  selectAllConversations(check, conversationList);
}

useConversationStatsRefetch({
  filters: conversationFilters,
  isDisabled: hasAppliedFiltersOrActiveFolders,
});
useEmitter(CMD_SWITCH_TAB, updateAssigneeTab);
useEmitter(CMD_MARK_UNREAD, markAsUnread);

// Encerrados (menu) shows the latest resolved conversations; leaving it goes back to Andamento
function applyClosedView() {
  if (isClosedView.value) {
    activeAssigneeTab.value = wootConstants.ASSIGNEE_TYPE.ALL;
    activeStatus.value = wootConstants.STATUS_TYPE.RESOLVED;
  } else if (isClosedTabActive.value) {
    activeAssigneeTab.value = wootConstants.ASSIGNEE_TYPE.ME;
    activeStatus.value = wootConstants.STATUS_TYPE.OPEN;
  }
}

// "Ver todos" switches Andamento between the agent's own and the team's conversations
function onTeamViewChange() {
  if (activeChatTypeTab.value !== wootConstants.ASSIGNEE_TYPE.ME) return;
  activeAssigneeTab.value = showTeamConversations.value
    ? wootConstants.ASSIGNEE_TYPE.ALL
    : wootConstants.ASSIGNEE_TYPE.ME;
  activeStatus.value = wootConstants.STATUS_TYPE.OPEN;
  resetAndFetchData();
}

function initializeConversationList() {
  store.dispatch('setChatListFilters', conversationFilters.value);
  setFiltersFromUISettings();
  applyClosedView();
  store.dispatch('setChatStatusFilter', activeStatus.value);
  store.dispatch('setChatSortFilter', activeSortBy.value);
  if (!applyRouteFilters()) resetAndFetchData();
  if (hasActiveFolders.value) {
    store.dispatch('campaigns/get');
  }
}

const onAddToKzFolder = async folderId => {
  try {
    const added = await addToKzFolder(folderId, [
      ...selectedConversations.value,
    ]);
    useAlert(t('KZ_FOLDERS.ADDED', { count: added }));
    resetBulkActions();
  } catch (error) {
    useAlert(t('KZ_FOLDERS.ERROR'));
  }
};

const onRemoveFromKzFolder = async folderId => {
  try {
    await removeFromKzFolder(folderId, [...selectedConversations.value]);
    useAlert(t('KZ_FOLDERS.REMOVED'));
    resetBulkActions();
  } catch (error) {
    useAlert(t('KZ_FOLDERS.ERROR'));
  }
};

// "Ações da pasta": loads every page of the folder and selects all its conversations, so
// the bulk bar (close, transfer, labels, message) acts on the whole folder. A folder holds
// at most 300 conversations, a few pages.
const MAX_FOLDER_PAGES = 15;
const isSelectingFolder = ref(false);
const folderConversationCount = computed(
  () => activeKzFolder.value?.conversation_ids?.length || 0
);

const selectWholeFolder = async () => {
  isSelectingFolder.value = true;
  try {
    for (let page = 0; page < MAX_FOLDER_PAGES; page += 1) {
      if (hasCurrentPageEndReached.value) break;
      loadMoreConversations();
      // eslint-disable-next-line no-await-in-loop
      await nextTick();
      // eslint-disable-next-line no-await-in-loop
      await until(chatListLoading).toBe(false);
    }
    selectAllConversations(true, conversationList);
    useAlert(
      t('KZ_FOLDERS.ACTIONS.SELECTED', { count: conversationList.value.length })
    );
  } finally {
    isSelectingFolder.value = false;
  }
};

const onBulkMoveToInbox = () => {
  inboxMigrationDialogRef.value.open({
    ids: [...selectedConversations.value],
    inboxIds: uniqueInboxes.value,
  });
};

const onBulkSendMessage = () => {
  bulkMessageDialogRef.value.open([...selectedConversations.value]);
};

onMounted(() => {
  loadKzFolders();
  const savedSort = uiSettings.value.conversations_filter_by?.order_by;
  // Restore account-gated sorts after the in-flight account request settles.
  if (isLastMessageSort(savedSort) && accountUIFlags.value.isFetchingItem) {
    watch(
      () => accountUIFlags.value.isFetchingItem,
      initializeConversationList,
      { once: true }
    );
    return;
  }
  initializeConversationList();
});

const deleteConversationDialogRef = ref(null);
const selectedConversationId = ref(null);

async function deleteConversation() {
  try {
    await store.dispatch('deleteConversation', selectedConversationId.value);
    redirectToConversationList();
    selectedConversationId.value = null;
    deleteConversationDialogRef.value.close();
    useAlert(t('CONVERSATION.SUCCESS_DELETE_CONVERSATION'));
  } catch (error) {
    useAlert(t('CONVERSATION.FAIL_DELETE_CONVERSATION'));
  }
}

const handleDelete = conversationId => {
  selectedConversationId.value = conversationId;
  deleteConversationDialogRef.value.open();
};

provide('selectConversation', selectConversation);
provide('deSelectConversation', deSelectConversation);
provide('assignAgent', onAssignAgent);
provide('assignTeam', onAssignTeam);
provide('assignLabels', onAssignLabels);
provide('removeLabels', onRemoveLabels);
provide('updateConversationStatus', handleResolveConversation);
provide('markAsUnread', markAsUnread);
provide('markAsRead', markAsRead);
provide('assignPriority', assignPriority);
provide('isConversationSelected', isConversationSelected);
provide('deleteConversation', handleDelete);
const closeConversationDialog = ref(null);
provide('openCloseConversation', chat =>
  closeConversationDialog.value.open(chat)
);
const holdConversationDialog = ref(null);
provide('openHoldConversation', chat =>
  holdConversationDialog.value.open(chat)
);

watch(activeTeam, () => resetAndFetchData());

watch(
  computed(() => props.conversationInbox),
  () => resetAndFetchData()
);
watch(
  computed(() => props.label),
  () => resetAndFetchData()
);
watch(
  computed(() => props.conversationType),
  () => {
    applyClosedView();
    resetAndFetchData();
  }
);
watch(
  computed(() => props.kzFolderId),
  () => resetAndFetchData()
);

watch(activeFolder, (newVal, oldVal) => {
  if (newVal !== oldVal) {
    store.dispatch('customViews/setActiveConversationFolder', newVal || null);
  }
  resetAndFetchData();
});

watch(chatLists, () => {
  chatsOnView.value = conversationList.value;
});

// Filters can be applied from outside the list, so clear the selection here.
watch(appliedFilters, () => resetBulkActions());
</script>

<template>
  <div
    class="flex flex-col flex-shrink-0 conversations-list-wrap bg-n-surface-1 relative"
    :class="[
      { hidden: !showConversationList },
      isOnExpandedLayout ? 'basis-full' : 'w-[340px] 2xl:w-[412px]',
    ]"
  >
    <slot />
    <ChatListHeader
      :page-title="pageTitle"
      :contact-filter="appliedContactFilter"
      :has-applied-filters="hasAppliedFilters"
      :has-active-folders="hasActiveFolders"
      :active-status="activeStatus"
      :is-on-expanded-layout="isOnExpandedLayout"
      :conversation-stats="conversationStats"
      :is-list-loading="chatListLoading && !conversationList.length"
      @add-folders="onClickOpenAddFoldersModal"
      @delete-folders="onClickOpenDeleteFoldersModal"
      @filters-modal="onToggleAdvanceFiltersModal"
      @reset-filters="resetFilters"
      @basic-filter-change="onBasicFilterChange"
    />
    <ListQuickActions
      v-model:on-hold-only="showOnlyOnHold"
      v-model:callback-only="showOnlyCallback"
      :is-refreshing="chatListLoading"
      @refresh="resetAndFetchData"
      @bulk-message="bulkMessageDialogRef.open(null, kzFolderId || null)"
    />
    <BulkMessageDialog ref="bulkMessageDialogRef" />
    <InboxMigrationDialog
      ref="inboxMigrationDialogRef"
      @migrated="resetBulkActions"
    />
    <div
      v-if="kzFolderId"
      class="flex flex-wrap items-center gap-2 px-3 py-2 border-b border-n-weak"
    >
      <span
        class="flex items-center gap-1 me-auto text-label-small text-n-slate-11"
      >
        <span class="i-lucide-folder size-3.5" />
        {{ $t('KZ_FOLDERS.ACTIONS.TITLE', { count: folderConversationCount }) }}
      </span>
      <NextButton
        :label="$t('KZ_FOLDERS.ACTIONS.SELECT_ALL')"
        icon="i-lucide-list-checks"
        :is-loading="isSelectingFolder"
        :disabled="!folderConversationCount"
        slate
        faded
        xs
        @click="selectWholeFolder"
      />
      <NextButton
        :label="$t('KZ_FOLDERS.ACTIONS.MESSAGE')"
        icon="i-lucide-send"
        :disabled="!folderConversationCount"
        xs
        @click="bulkMessageDialogRef.open(null, kzFolderId)"
      />
      <HelpTip
        :title="$t('KZ_FOLDERS.ACTIONS.HELP_TITLE')"
        :text="$t('KZ_FOLDERS.ACTIONS.HELP')"
      />
    </div>

    <TeleportWithDirection
      v-if="showAddFoldersModal"
      to="#saveFilterTeleportTarget"
    >
      <SaveCustomView
        v-model="appliedFilter"
        :custom-views-query="foldersQuery"
        :open-last-saved-item="openLastSavedItemInFolder"
        @close="onCloseAddFoldersModal"
      />
    </TeleportWithDirection>

    <DeleteCustomViews
      v-if="showDeleteFoldersModal"
      v-model:show="showDeleteFoldersModal"
      :active-custom-view="activeFolder"
      :custom-views-id="foldersId"
      :open-last-item-after-delete="openLastItemAfterDeleteInFolder"
      @close="onCloseDeleteFoldersModal"
    />

    <CloseConversationDialog ref="closeConversationDialog" />
    <HoldConversationDialog ref="holdConversationDialog" />
    <label class="relative flex items-center mx-3 mb-2">
      <span
        class="absolute i-lucide-search size-3.5 ltr:left-2.5 rtl:right-2.5 text-n-slate-10"
      />
      <input
        v-model="quickSearch"
        type="search"
        class="!mb-0 w-full !h-8 !py-1 ltr:!pl-8 rtl:!pr-8 text-sm"
        :placeholder="$t('CHAT_LIST.QUICK_SEARCH')"
        :aria-label="$t('CHAT_LIST.QUICK_SEARCH')"
      />
    </label>
    <div
      v-if="!isClosedView && !hasAppliedFiltersOrActiveFolders"
      class="flex items-center justify-between gap-2 px-3 pb-1"
    >
      <ConversationScopeFilter />
      <label
        v-if="canSeeTeamView"
        :title="$t('CHAT_LIST.TEAM_VIEW_HINT')"
        class="flex flex-shrink-0 items-center gap-2 text-label-small text-n-slate-12"
      >
        {{ $t('CHAT_LIST.TEAM_VIEW') }}
        <Switch v-model="showTeamConversations" @change="onTeamViewChange" />
      </label>
    </div>
    <ChatTypeTabs
      v-if="!hasAppliedFiltersOrActiveFolders && !isClosedView"
      data-tour="queue-tabs"
      :items="chatTypeTabItems"
      :active-tab="activeChatTypeTab"
      is-compact
      @chat-tab-change="onChatTypeTabChange"
    />
    <div class="flex items-center justify-between gap-2 px-3 pt-2">
      <button
        type="button"
        class="inline-flex items-center gap-1 px-2 py-0.5 text-xs rounded-full outline outline-1 transition-colors"
        :class="
          showOnlyStarred
            ? 'bg-n-amber-3 text-n-amber-11 outline-n-amber-6'
            : 'text-n-slate-11 outline-n-weak hover:bg-n-alpha-2'
        "
        @click="showOnlyStarred = !showOnlyStarred"
      >
        <Icon
          :icon="showOnlyStarred ? 'i-ri-star-fill' : 'i-ri-star-line'"
          class="size-3.5"
        />
        {{ $t('CHAT_LIST.FAVORITES_FILTER') }}
      </button>
      <HelpTip
        :title="$t('HELP_TIP.QUEUES.TITLE')"
        :text="$t('HELP_TIP.QUEUES.TEXT')"
      />
    </div>

    <p
      v-if="!chatListLoading && !conversationList.length"
      class="flex overflow-auto justify-center items-center p-4"
    >
      {{ $t('CHAT_LIST.LIST.404') }}
    </p>
    <ConversationBulkActions
      :conversations="selectedConversations"
      :all-conversations-selected="allConversationsSelected"
      :selected-inboxes="uniqueInboxes"
      :show-open-action="allSelectedConversationsStatus('open')"
      :show-resolved-action="allSelectedConversationsStatus('resolved')"
      :show-snoozed-action="allSelectedConversationsStatus('snoozed')"
      :kz-folder-id="kzFolderId"
      :class="isOnExpandedLayout && 'sm:!w-[24rem] !w-full'"
      @select-all-conversations="toggleSelectAll"
      @add-to-folder="onAddToKzFolder"
      @remove-from-folder="onRemoveFromKzFolder"
      @send-message="onBulkSendMessage"
      @move-to-inbox="onBulkMoveToInbox"
    />
    <ConversationList
      :conversation-list="conversationList"
      :is-loading="chatListLoading"
      :show-end-of-list-message="showEndOfListMessage"
      :label="label"
      :team-id="teamId"
      :folders-id="foldersId"
      :kz-folder-id="kzFolderId"
      :conversation-type="conversationType"
      :show-assignee="showAssigneeInConversationCard"
      :is-on-expanded-layout="isOnExpandedLayout"
      @load-more="loadMoreConversations"
    />
    <Dialog
      ref="deleteConversationDialogRef"
      type="alert"
      :title="
        $t('CONVERSATION.DELETE_CONVERSATION.TITLE', {
          conversationId: selectedConversationId,
        })
      "
      :description="$t('CONVERSATION.DELETE_CONVERSATION.DESCRIPTION')"
      :confirm-button-label="$t('CONVERSATION.DELETE_CONVERSATION.CONFIRM')"
      @confirm="deleteConversation"
      @close="selectedConversationId = null"
    />
    <TeleportWithDirection
      v-if="showAdvancedFilters"
      to="#conversationFilterTeleportTarget"
    >
      <ConversationFilter
        v-model="appliedFilter"
        :folder-name="activeFolderName"
        :is-folder-view="hasActiveFolders"
        @apply-filter="onApplyFilter"
        @update-folder="onUpdateSavedFilter"
        @close="closeAdvanceFiltersModal"
      />
    </TeleportWithDirection>
    <ConversationResolveAttributesModal
      ref="resolveAttributesModalRef"
      @submit="handleResolveWithAttributes"
    />
  </div>
</template>
