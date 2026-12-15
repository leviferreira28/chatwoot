<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import Auth from 'dashboard/api/auth';
import { useMapGetter } from 'dashboard/composables/store';
import { useAgentPause } from 'dashboard/composables/useAgentPause';
import { isVoiceCallEnabled } from 'dashboard/helper/inbox';
import Avatar from 'next/avatar/Avatar.vue';
import SidebarProfileMenuStatus from 'dashboard/components-next/sidebar/SidebarProfileMenuStatus.vue';
import {
  DropdownContainer,
  DropdownBody,
  DropdownSeparator,
  DropdownItem,
} from 'next/dropdown-menu/base';

// The agent's menu at the top right, like ZPRO's: who is signed in, their status, a pause,
// their profile, the version, and signing out
const { t } = useI18n();
const { openStartDialog } = useAgentPause();

const currentUser = useMapGetter('getCurrentUser');
const currentUserAvailability = useMapGetter('getCurrentUserAvailability');
const currentRole = useMapGetter('getCurrentRole');
const inboxes = useMapGetter('inboxes/getInboxes');
const globalConfig = useMapGetter('globalConfig/get');

const hasVoiceInbox = computed(() => inboxes.value.some(isVoiceCallEnabled));

const roleLabel = computed(() =>
  currentRole.value === 'administrator'
    ? t('AGENT_MGMT.AGENT_TYPES.ADMINISTRATOR')
    : t('AGENT_MGMT.AGENT_TYPES.AGENT')
);

const menuItems = computed(() =>
  [
    {
      show: true,
      label: t('AGENT_PAUSE.MENU_ITEM'),
      icon: 'i-lucide-coffee',
      click: openStartDialog,
    },
    {
      show: true,
      label: t('USER_MENU.PROFILE'),
      icon: 'i-lucide-user-pen',
      link: { name: 'profile_settings_index' },
    },
    {
      show: currentUser.value.type === 'SuperAdmin',
      label: t('SIDEBAR_ITEMS.SUPER_ADMIN_CONSOLE'),
      icon: 'i-lucide-castle',
      link: '/super_admin',
      nativeLink: true,
      target: '_blank',
    },
  ].filter(item => item.show)
);
</script>

<template>
  <DropdownContainer class="relative">
    <template #trigger="{ toggle, isOpen }">
      <button
        v-tooltip.bottom="currentUser.available_name"
        type="button"
        class="grid place-content-center size-9 rounded-full transition-colors hover:bg-n-alpha-2"
        :class="{ 'bg-n-alpha-2': isOpen }"
        :aria-label="$t('USER_MENU.OPEN')"
        @click="toggle"
      >
        <Avatar
          :size="30"
          :name="currentUser.available_name"
          :src="currentUser.avatar_url"
          :status="currentUserAvailability"
        />
      </button>
    </template>
    <DropdownBody class="top-11 end-0 z-50 w-72">
      <div class="flex flex-col gap-1 px-2 py-1.5">
        <span class="text-body-main font-medium text-n-slate-12 truncate">
          {{ currentUser.available_name }}
        </span>
        <span class="text-label-small text-n-slate-11 truncate">
          {{ currentUser.email }}
        </span>
        <span
          class="self-start px-2 py-0.5 mt-0.5 rounded-md bg-n-alpha-2 text-label-small text-n-slate-12"
        >
          {{ roleLabel }}
        </span>
        <span
          v-if="globalConfig.appVersion"
          class="flex items-center gap-1 mt-1 text-label-small text-n-slate-11"
        >
          <span class="i-lucide-tag size-3" />
          {{ $t('USER_MENU.VERSION', { version: globalConfig.appVersion }) }}
        </span>
      </div>
      <DropdownSeparator />
      <SidebarProfileMenuStatus :has-voice-inbox="hasVoiceInbox" />
      <DropdownSeparator />
      <DropdownItem v-for="item in menuItems" :key="item.label" v-bind="item" />
      <DropdownSeparator />
      <DropdownItem
        :label="$t('SIDEBAR_ITEMS.LOGOUT')"
        icon="i-lucide-log-out"
        class="text-n-ruby-11"
        :click="Auth.logout"
      />
    </DropdownBody>
  </DropdownContainer>
</template>
