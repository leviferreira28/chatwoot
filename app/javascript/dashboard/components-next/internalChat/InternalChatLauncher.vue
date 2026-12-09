<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { useMapGetter } from 'dashboard/composables/store';
import { useInternalChat } from 'dashboard/composables/useInternalChat';

const NOTICE_DURATION_MS = 6000;
const CHAT_ROUTE = 'internal_chat_index';

const route = useRoute();
const router = useRouter();
const currentUserId = useMapGetter('getCurrentUserID');
const { totalUnread, lastIncoming, fetchRooms, setCurrentUser } =
  useInternalChat();

const notice = ref(null);
let noticeTimer = null;

const isOnChatPage = computed(() => route.name === CHAT_ROUTE);

const openChat = roomId => {
  notice.value = null;
  router.push({ name: CHAT_ROUTE, params: roomId ? { roomId } : {} });
};

watch(lastIncoming, message => {
  if (!message || isOnChatPage.value) return;
  notice.value = message;
  clearTimeout(noticeTimer);
  noticeTimer = setTimeout(() => {
    notice.value = null;
  }, NOTICE_DURATION_MS);
});

watch(
  currentUserId,
  userId => {
    setCurrentUser(userId);
  },
  { immediate: true }
);

onMounted(() => {
  fetchRooms().catch(() => {});
});
</script>

<template>
  <div>
    <div
      v-if="!isOnChatPage"
      class="fixed bottom-4 end-20 z-40 flex flex-col items-end gap-2"
    >
      <button
        v-if="notice"
        type="button"
        class="w-72 p-3 flex flex-col gap-1 text-start rounded-2xl bg-n-surface-1 outline outline-1 -outline-offset-1 outline-n-weak shadow-lg"
        @click="openChat(notice.room_id)"
      >
        <span class="text-label-small text-n-slate-11">
          {{
            $t('INTERNAL_CHAT.NEW_MESSAGE_FROM', { name: notice.sender?.name })
          }}
          <template v-if="notice.roomType !== 'direct'">
            {{
              $t('INTERNAL_CHAT.IN_ROOM', {
                room:
                  notice.roomType === 'general'
                    ? $t('INTERNAL_CHAT.GENERAL')
                    : notice.roomName,
              })
            }}
          </template>
        </span>
        <span class="text-body-main text-n-slate-12 line-clamp-2">
          {{ notice.content || $t('INTERNAL_CHAT.ATTACHMENT') }}
        </span>
      </button>
      <button
        type="button"
        class="relative grid place-content-center size-12 rounded-full bg-n-slate-12 text-n-surface-1 shadow-lg"
        :title="$t('INTERNAL_CHAT.TITLE')"
        @click="openChat()"
      >
        <span class="i-lucide-messages-square size-5" />
        <span
          v-if="totalUnread"
          class="absolute -top-1 -end-1 min-w-5 h-5 px-1 grid place-content-center rounded-full bg-n-ruby-9 text-white text-label-small"
        >
          {{ totalUnread }}
        </span>
      </button>
    </div>
  </div>
</template>
