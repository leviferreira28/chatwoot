<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute, useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import { useInternalChat } from 'dashboard/composables/useInternalChat';
import FloatingWindow from 'dashboard/components-next/floatingWindow/FloatingWindow.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import RoomList from 'dashboard/routes/dashboard/internalChat/components/RoomList.vue';
import RoomConversation from 'dashboard/routes/dashboard/internalChat/components/RoomConversation.vue';
import NewRoomDialog from 'dashboard/routes/dashboard/internalChat/components/NewRoomDialog.vue';

// Mini internal chat that floats over any dashboard page, opened from the sidebar
// toolbar, plus the short notice shown when a message arrives while it is closed.
const NOTICE_DURATION_MS = 6000;
const CHAT_ROUTE = 'internal_chat_index';
const WINDOW_WIDTH_REM = 22;
const WINDOW_HEIGHT_REM = 30;
// Opens beside the phone window instead of on top of it
const DEFAULT_END_OFFSET_REM = 19;

const { t } = useI18n();
const route = useRoute();
const router = useRouter();
const store = useStore();
const agents = useMapGetter('agents/getAgents');
const currentUserId = useMapGetter('getCurrentUserID');
const {
  rooms,
  activeRoomId,
  activeRoom,
  lastIncoming,
  isWindowOpen,
  fetchRooms,
  openRoom,
  startDirect,
  createGroup,
  setCurrentUser,
} = useInternalChat();

const newRoomDialogRef = ref(null);
const notice = ref(null);
let noticeTimer = null;

const isOnChatPage = computed(() => route.name === CHAT_ROUTE);
const isVisible = computed(() => isWindowOpen.value && !isOnChatPage.value);

const openWindow = roomId => {
  notice.value = null;
  isWindowOpen.value = true;
  if (roomId) openRoom(roomId);
};

const closeWindow = () => {
  isWindowOpen.value = false;
  openRoom(null);
};

const openFullPage = () => {
  const roomId = activeRoomId.value;
  isWindowOpen.value = false;
  router.push({ name: CHAT_ROUTE, params: roomId ? { roomId } : {} });
};

const handleCreateDirect = async userId => {
  try {
    const room = await startDirect(userId);
    newRoomDialogRef.value.close();
    openRoom(room.id);
  } catch (error) {
    useAlert(t('INTERNAL_CHAT.CREATE_ERROR'));
  }
};

const handleCreateGroup = async payload => {
  try {
    const room = await createGroup(payload);
    newRoomDialogRef.value.close();
    openRoom(room.id);
  } catch (error) {
    useAlert(t('INTERNAL_CHAT.CREATE_ERROR'));
  }
};

watch(lastIncoming, message => {
  if (!message || isOnChatPage.value) return;
  if (isVisible.value && activeRoomId.value === message.room_id) return;
  notice.value = message;
  clearTimeout(noticeTimer);
  noticeTimer = setTimeout(() => {
    notice.value = null;
  }, NOTICE_DURATION_MS);
});

watch(isVisible, visible => {
  if (visible) store.dispatch('agents/get');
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
    <FloatingWindow
      v-if="isVisible"
      :title="$t('INTERNAL_CHAT.TITLE')"
      storage-key="internal-chat"
      :width="WINDOW_WIDTH_REM"
      :height="WINDOW_HEIGHT_REM"
      :default-end-offset="DEFAULT_END_OFFSET_REM"
      @close="closeWindow"
    >
      <template #actions>
        <Button
          v-tooltip.top="$t('INTERNAL_CHAT.OPEN_FULL_PAGE')"
          icon="i-lucide-maximize-2"
          ghost
          slate
          xs
          @click="openFullPage"
        />
      </template>

      <RoomConversation v-if="activeRoom" compact>
        <template #start>
          <Button
            v-tooltip.top="$t('INTERNAL_CHAT.BACK_TO_ROOMS')"
            icon="i-lucide-arrow-left"
            ghost
            slate
            xs
            @click="openRoom(null)"
          />
        </template>
      </RoomConversation>
      <RoomList
        v-else
        compact
        :rooms="rooms"
        :active-room-id="activeRoomId"
        @select="openRoom"
        @new-direct="newRoomDialogRef.open('direct')"
        @new-group="newRoomDialogRef.open('group')"
      />
    </FloatingWindow>

    <NewRoomDialog
      ref="newRoomDialogRef"
      :agents="agents"
      :current-user-id="currentUserId"
      @create-direct="handleCreateDirect"
      @create-group="handleCreateGroup"
    />

    <button
      v-if="notice"
      type="button"
      class="fixed bottom-4 end-4 z-50 w-72 p-3 flex flex-col gap-1 text-start rounded-2xl bg-n-surface-1 outline outline-1 -outline-offset-1 outline-n-weak shadow-lg"
      @click="openWindow(notice.room_id)"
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
  </div>
</template>
