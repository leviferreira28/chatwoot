<script setup>
import { computed, onMounted, ref } from 'vue';
import { useRouter } from 'vue-router';
import { onClickOutside } from '@vueuse/core';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { dynamicTime } from 'shared/helpers/timeHelper';
import { useNovidadesNews } from 'dashboard/composables/useNovidadesNews';

// Top bar bell, like ZPRO: the latest notifications, and a click opens the conversation
// itself in Conversas (not the notification page)
const LIST_SIZE = 15;

const store = useStore();
const router = useRouter();
const accountId = useMapGetter('getCurrentAccountId');
const meta = useMapGetter('notifications/getMeta');
const unreadCount = useMapGetter('notifications/getUnreadCount');

const menuRef = ref(null);
const isOpen = ref(false);
onClickOutside(menuRef, () => {
  isOpen.value = false;
});

const notifications = computed(() =>
  store.getters['notifications/getFilteredNotifications']({ sortOrder: 'desc' })
    .filter(item => item.primary_actor)
    .slice(0, LIST_SIZE)
);
const badge = computed(() =>
  unreadCount.value > 99 ? '99+' : unreadCount.value
);

// Unseen "Novidades" show on the bell too: a blue dot, and a line at the top of the list
const { unseen: unseenNews } = useNovidadesNews();
const openNovidades = () => {
  isOpen.value = false;
  router.push({ name: 'kz_novidades', params: { accountId: accountId.value } });
};

const toggle = () => {
  isOpen.value = !isOpen.value;
  if (isOpen.value) store.dispatch('notifications/index', { page: 1 });
};

const open = async notification => {
  isOpen.value = false;
  if (!notification.read_at) {
    await store.dispatch('notifications/read', {
      id: notification.id,
      primaryActorId: notification.primary_actor_id,
      primaryActorType: notification.primary_actor_type,
      unreadCount: meta.value.unreadCount,
    });
    store.dispatch('notifications/unReadCount');
  }
  router.push({
    name: 'inbox_conversation',
    params: {
      accountId: accountId.value,
      conversation_id: notification.primary_actor.id,
    },
  });
};

const readAll = () => store.dispatch('notifications/readAll');

const openAll = () => {
  isOpen.value = false;
  router.push({ name: 'inbox_view', params: { accountId: accountId.value } });
};

onMounted(() => store.dispatch('notifications/unReadCount'));
</script>

<template>
  <div ref="menuRef" class="relative">
    <button
      v-tooltip.bottom="$t('NOTIFICATION_BELL.TITLE')"
      type="button"
      class="relative grid place-content-center h-8 w-9 rounded-xl transition-colors"
      :class="
        isOpen
          ? 'text-n-slate-12 bg-n-alpha-2'
          : 'text-n-slate-11 bg-n-alpha-1 hover:bg-n-alpha-2'
      "
      :aria-label="$t('NOTIFICATION_BELL.TITLE')"
      :aria-expanded="isOpen"
      @click="toggle"
    >
      <span class="i-ph-bell-duotone size-[1.125rem]" />
      <span
        v-if="unreadCount"
        class="absolute -top-1 -end-1 min-w-4 h-4 px-1 grid place-content-center rounded-full bg-n-ruby-9 text-white text-xxs leading-none outline outline-2 outline-n-surface-1"
      >
        {{ badge }}
      </span>
      <span
        v-else-if="unseenNews.length"
        class="absolute top-0.5 end-0.5 size-2.5 rounded-full bg-n-blue-9 outline outline-2 outline-n-surface-1"
      />
    </button>
    <div
      v-if="isOpen"
      class="absolute z-50 end-0 top-10 w-[22rem] max-w-[calc(100vw-1.5rem)] rounded-xl shadow-lg bg-n-solid-2 outline outline-1 outline-n-weak"
    >
      <div
        class="flex items-center justify-between gap-2 px-4 pt-3 pb-2 border-b border-n-weak"
      >
        <p class="mb-0 text-sm font-semibold text-n-slate-12">
          {{ $t('NOTIFICATION_BELL.TITLE') }}
        </p>
        <button
          v-if="unreadCount"
          type="button"
          class="text-xs text-n-blue-11 hover:underline"
          @click="readAll"
        >
          {{ $t('NOTIFICATION_BELL.READ_ALL') }}
        </button>
      </div>
      <ul class="flex flex-col m-0 p-1 list-none max-h-96 overflow-y-auto">
        <li v-if="unseenNews.length">
          <button
            type="button"
            class="flex items-center w-full gap-2 px-3 py-2 rounded-lg text-start bg-n-blue-2 hover:bg-n-blue-3"
            @click="openNovidades"
          >
            <span
              class="i-lucide-sparkles size-4 flex-shrink-0 text-n-blue-11"
            />
            <span class="text-sm text-n-slate-12">
              {{
                $t('NOTIFICATION_BELL.NOVIDADES', { count: unseenNews.length })
              }}
            </span>
          </button>
        </li>
        <li v-for="notification in notifications" :key="notification.id">
          <button
            type="button"
            class="flex items-start w-full gap-2 px-3 py-2 rounded-lg text-start hover:bg-n-alpha-1"
            @click="open(notification)"
          >
            <span
              class="mt-1.5 size-2 flex-shrink-0 rounded-full"
              :class="notification.read_at ? 'bg-transparent' : 'bg-n-blue-9'"
            />
            <span class="flex flex-col min-w-0">
              <span class="text-sm text-n-slate-12 line-clamp-2">
                {{ notification.push_message_title }}
              </span>
              <span class="text-xs text-n-slate-11">
                {{
                  $t('NOTIFICATION_BELL.META', {
                    id: notification.primary_actor.id,
                    time: dynamicTime(notification.last_activity_at),
                  })
                }}
              </span>
            </span>
          </button>
        </li>
        <li
          v-if="!notifications.length"
          class="px-3 py-6 text-center text-sm text-n-slate-11"
        >
          {{ $t('NOTIFICATION_BELL.EMPTY') }}
        </li>
      </ul>
      <button
        type="button"
        class="w-full px-4 py-2 border-t border-n-weak text-xs text-n-slate-11 hover:text-n-slate-12"
        @click="openAll"
      >
        {{ $t('NOTIFICATION_BELL.SEE_ALL') }}
      </button>
    </div>
  </div>
</template>
