<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute, useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import { useInternalChat } from 'dashboard/composables/useInternalChat';
import { vOnClickOutside } from '@vueuse/components';
import Button from 'dashboard/components-next/button/Button.vue';
import RoomList from 'dashboard/routes/dashboard/internalChat/components/RoomList.vue';
import RoomConversation from 'dashboard/routes/dashboard/internalChat/components/RoomConversation.vue';
import NewRoomDialog from 'dashboard/routes/dashboard/internalChat/components/NewRoomDialog.vue';

// Small internal chat panel that drops down from the Chat button of the top bar.
// It closes when the agent clicks outside it or goes to another page; messages that
// arrive while it is closed show up as the unread badge on that button.
const CHAT_ROUTE = 'internal_chat_index';
// Clicks here do not count as outside: the Chat button toggles the panel itself and
// the new room dialog and popovers are rendered outside the panel
const OUTSIDE_CLICK_IGNORE = [
  '[data-internal-chat-toggle]',
  'dialog',
  '[data-popover-content]',
  '[data-popover-backdrop]',
];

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
  isWindowOpen,
  fetchRooms,
  openRoom,
  startDirect,
  createGroup,
  setCurrentUser,
} = useInternalChat();

const newRoomDialogRef = ref(null);

const isOnChatPage = computed(() => route.name === CHAT_ROUTE);
const isVisible = computed(() => isWindowOpen.value && !isOnChatPage.value);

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

const closeOnOutsideClick = () => {
  if (isVisible.value) closeWindow();
};

watch(
  () => route.fullPath,
  () => {
    if (isWindowOpen.value) closeWindow();
  }
);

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
    <section
      v-if="isVisible"
      v-on-click-outside="[
        closeOnOutsideClick,
        { ignore: OUTSIDE_CLICK_IGNORE },
      ]"
      class="fixed z-50 flex flex-col overflow-hidden bg-n-surface-1 inset-0 md:inset-auto md:top-12 md:end-3 md:w-[22rem] md:h-[30rem] md:max-h-[calc(100vh-4rem)] md:rounded-xl md:outline md:outline-1 md:-outline-offset-1 md:outline-n-weak md:shadow-xl"
      :aria-label="$t('INTERNAL_CHAT.TITLE')"
    >
      <header
        class="flex items-center justify-between gap-2 h-10 px-3 border-b border-n-weak"
      >
        <span class="text-label text-n-slate-12">
          {{ $t('INTERNAL_CHAT.TITLE') }}
        </span>
        <div class="flex items-center gap-1">
          <Button
            v-tooltip.bottom="$t('INTERNAL_CHAT.OPEN_FULL_PAGE')"
            icon="i-lucide-maximize-2"
            ghost
            slate
            xs
            @click="openFullPage"
          />
          <Button
            icon="i-lucide-x"
            ghost
            slate
            xs
            :aria-label="$t('INTERNAL_CHAT.CLOSE')"
            @click="closeWindow"
          />
        </div>
      </header>

      <div class="flex flex-col flex-1 min-h-0">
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
      </div>
    </section>

    <NewRoomDialog
      ref="newRoomDialogRef"
      :agents="agents"
      :current-user-id="currentUserId"
      @create-direct="handleCreateDirect"
      @create-group="handleCreateGroup"
    />
  </div>
</template>
