<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute, useRouter } from 'vue-router';
import { useToggle } from '@vueuse/core';
import { vOnClickOutside } from '@vueuse/components';
import { useMapGetter } from 'dashboard/composables/store';
import DropdownMenu from 'dashboard/components-next/dropdown-menu/DropdownMenu.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import SidebarUnreadBadge from 'dashboard/components-next/sidebar/SidebarUnreadBadge.vue';

// "Filtrar" at the top of the conversation list: shows the list of one channel, team or label
// (in place of those submenus in the menu), each with its unread count. The filter in use
// shows as a chip; its × goes back to every conversation.
const SCOPES = {
  INBOX: 'inbox',
  TEAM: 'team',
  LABEL: 'label',
};

const { t } = useI18n();
const route = useRoute();
const router = useRouter();
const [isOpen, toggle] = useToggle();
const searchQuery = ref('');

const inboxes = useMapGetter('inboxes/getUsableInboxes');
const teams = useMapGetter('teams/getMyTeams');
const labels = useMapGetter('labels/getLabelsOnSidebar');
const getInboxUnreadCount = useMapGetter(
  'conversationUnreadCounts/getInboxUnreadCount'
);
const getTeamUnreadCount = useMapGetter(
  'conversationUnreadCounts/getTeamUnreadCount'
);
const getLabelUnreadCount = useMapGetter(
  'conversationUnreadCounts/getLabelUnreadCount'
);

const matches = label =>
  !searchQuery.value ||
  label.toLowerCase().includes(searchQuery.value.toLowerCase());

const menuSections = computed(() =>
  [
    {
      title: t('CHAT_LIST.SCOPE_FILTER.INBOXES'),
      items: (inboxes.value || []).map(inbox => ({
        label: inbox.name,
        value: `${SCOPES.INBOX}-${inbox.id}`,
        scope: SCOPES.INBOX,
        id: inbox.id,
        icon: 'i-lucide-inbox',
        unread: getInboxUnreadCount.value(inbox.id),
      })),
    },
    {
      title: t('CHAT_LIST.SCOPE_FILTER.TEAMS'),
      items: (teams.value || []).map(team => ({
        label: team.name,
        value: `${SCOPES.TEAM}-${team.id}`,
        scope: SCOPES.TEAM,
        id: team.id,
        icon: 'i-lucide-users',
        unread: getTeamUnreadCount.value(team.id),
      })),
    },
    {
      title: t('CHAT_LIST.SCOPE_FILTER.LABELS'),
      items: (labels.value || []).map(label => ({
        label: label.title,
        value: `${SCOPES.LABEL}-${label.id}`,
        scope: SCOPES.LABEL,
        id: label.title,
        icon: 'i-lucide-tag',
        unread: getLabelUnreadCount.value(label.id),
      })),
    },
  ]
    .map(section => ({
      ...section,
      items: section.items.filter(item => matches(item.label)),
    }))
    .filter(section => section.items.length)
);

// The channel, team or label the list is showing now, from the page's address
const activeScope = computed(() => {
  const { inbox_id: inboxId, teamId, label } = route.params;
  if (inboxId) {
    const inbox = (inboxes.value || []).find(
      item => String(item.id) === String(inboxId)
    );
    return (
      inbox && { kind: t('CHAT_LIST.SCOPE_FILTER.INBOX'), name: inbox.name }
    );
  }
  if (teamId) {
    const team = (teams.value || []).find(
      item => String(item.id) === String(teamId)
    );
    return team && { kind: t('CHAT_LIST.SCOPE_FILTER.TEAM'), name: team.name };
  }
  if (label) return { kind: t('CHAT_LIST.SCOPE_FILTER.LABEL'), name: label };
  return null;
});

const SCOPE_ROUTES = {
  [SCOPES.INBOX]: id => ({ name: 'inbox_dashboard', params: { inbox_id: id } }),
  [SCOPES.TEAM]: id => ({ name: 'team_conversations', params: { teamId: id } }),
  [SCOPES.LABEL]: id => ({
    name: 'label_conversations',
    params: { label: id },
  }),
};

const accountParams = () => ({ accountId: route.params.accountId });

const choose = item => {
  const target = SCOPE_ROUTES[item.scope](item.id);
  router.push({
    ...target,
    params: { ...accountParams(), ...target.params },
  });
  toggle(false);
};

const clearScope = () => {
  router.push({ name: 'home', params: accountParams() });
};

const open = () => {
  searchQuery.value = '';
  toggle();
};
</script>

<template>
  <div class="flex items-center gap-1.5 min-w-0">
    <div
      v-on-click-outside="() => toggle(false)"
      class="relative flex items-center"
    >
      <Button
        :label="$t('CHAT_LIST.SCOPE_FILTER.BUTTON')"
        icon="i-lucide-list-filter"
        :variant="isOpen ? 'faded' : 'ghost'"
        slate
        xs
        @click="open"
      />
      <DropdownMenu
        v-if="isOpen"
        :menu-sections="menuSections"
        show-search
        disable-local-filtering
        class="mt-1 ltr:left-0 rtl:right-0 top-full w-64 max-h-96"
        @search="searchQuery = $event"
        @action="choose"
      >
        <template #trailing-icon="{ item }">
          <SidebarUnreadBadge class="ms-auto" :count="item.unread" />
        </template>
      </DropdownMenu>
    </div>
    <span
      v-if="activeScope"
      class="flex items-center gap-1 min-w-0 ps-2 pe-1 py-0.5 rounded-full text-label-small bg-n-teal-3 text-n-teal-11"
    >
      <span class="truncate"
        >{{ activeScope.kind }}: {{ activeScope.name }}</span
      >
      <button
        type="button"
        class="grid place-content-center size-4 rounded-full hover:bg-n-teal-5"
        :aria-label="$t('CHAT_LIST.SCOPE_FILTER.CLEAR')"
        @click="clearScope"
      >
        <span class="i-lucide-x size-3" />
      </button>
    </span>
  </div>
</template>
